#!/usr/bin/env bash
# Managed by multy (modules/captain-cluster/templates): edits here are overwritten by the next tenant apply.
# Steps of .github/workflows/captain-upgrade.yml: captain-upgrade.sh plan|upgrade (MODE=diff stops after plan)
#
# Never print a full diff: it contains credentials from the values of Argo CD Applications.
set -euo pipefail

# Run in the codespaces image this captain is pinned to, so CI and an operator use the same tools. The AutoGlue profile,
# the kubeconfig and the port forward live in the container and go away with it.
if [ -z "${IN_CODESPACES_IMAGE:-}" ]; then
  version=$(grep -A1 'name: codespace_version' VERSIONS/glueops.yaml | sed -n 's/^ *version: *//p')
  exec docker run --rm --init --entrypoint bash \
    -v "$GITHUB_WORKSPACE:$GITHUB_WORKSPACE" -v "$RUNNER_TEMP:$RUNNER_TEMP" -w "$GITHUB_WORKSPACE" \
    -e IN_CODESPACES_IMAGE=1 -e HOME=/home/vscode -e RUNNER_TEMP -e MODE -e COMPONENT -e AUTOGLUE_API_KEY -e GH_TOKEN \
    -e GITHUB_OUTPUT -e GITHUB_STEP_SUMMARY -e GITHUB_REF -e GITHUB_REF_NAME -e GITHUB_REPOSITORY \
    -e GITHUB_REPOSITORY_OWNER -e GITHUB_SERVER_URL -e GITHUB_SHA -e GITHUB_TRIGGERING_ACTOR \
    "ghcr.io/glueops/codespaces:$version" "$0" "$@"
fi

NAMESPACE=glueops-core
FQDN=${GITHUB_REPOSITORY#*/}
WORK=$(mktemp -d)                     # holds full diffs: must not outlive the container
APPROVED=$RUNNER_TEMP/captain-upgrade # what was approved, kept for the upgrade step
export KUBECONFIG=$WORK/kubeconfig
mkdir -p "$APPROVED"

# Without this, bash ignores a cancelled run while a command is running, and could go on to start the next upgrade.
trap 'exit 130' INT

summary() { printf '%s\n' "$*" >>"$GITHUB_STEP_SUMMARY"; }

die() {
  local msg
  msg=${*//$'\n'/ }
  echo "::error::$msg" >&2 # stdout is captured when pin calls this
  summary "**$msg**"
  exit 1
}

connect() {
  local endpoint error
  [ -n "${AUTOGLUE_API_KEY:-}" ] || die "The AUTOGLUE_API_KEY secret is missing. Nothing was changed."
  case $GITHUB_REPOSITORY_OWNER in
    production-captains) endpoint=prod ;;
    development-captains) endpoint=nonprod ;;
    *) die "No AutoGlue endpoint is known for the $GITHUB_REPOSITORY_OWNER organization. Nothing was changed." ;;
  esac

  local key=$AUTOGLUE_API_KEY
  unset AUTOGLUE_API_KEY
  printf %s "$key" |
    gluekube-ssh profile add ci --endpoint "$endpoint" --api-key-stdin -o json >"$WORK/connect.json" 2>/dev/null &&
    gluekube-ssh kubectl "$FQDN" --profile ci --org "${FQDN#*.}" --kubeconfig "$KUBECONFIG" --detach -o json \
      >"$WORK/connect.json" 2>/dev/null &&
    kubectl get --raw /readyz --request-timeout=20s >/dev/null && return

  # The "not found" errors list every organization the key can see.
  error=$(jq -r '.error // "the API server did not answer"' "$WORK/connect.json" | sed 's/; available:.*//' || true)
  die "Could not connect to $FQDN: ${error:-unknown error}. Nothing was changed."
}

# A run keeps the commit it started from, so a re-run or a long approval could apply old pins.
check_pins_are_current() {
  local here main paths='argocd.yaml overrides.yaml platform.yaml VERSIONS'
  [ "$GITHUB_REF" = refs/heads/main ] || die "Run this workflow from main, not $GITHUB_REF_NAME. Nothing was changed."
  # shellcheck disable=SC2086
  here=$(git -c safe.directory="$PWD" ls-tree HEAD $paths | awk '{print $4, $3}' | sort)
  main=$(gh api "repos/$GITHUB_REPOSITORY/git/trees/main" -q '.tree[] | .path + " " + .sha' |
    grep -E "^(${paths// /|}) " | sort)
  [ "$here" = "$main" ] ||
    die "The pins or values on main changed after this run's commit. Nothing was changed. Start a new run."
}

pin() {
  local v
  v=$(yq -e ".versions[] | select(.name == \"$1\") | .version" VERSIONS/glueops.yaml)
  [[ $v =~ ^v?[0-9][0-9A-Za-z.+-]*$ ]] || die "VERSIONS/glueops.yaml has no usable $1. Nothing was changed."
  echo "$v"
}

# A check that only matters for an upgrade: a diff lists it and goes on comparing.
upgrade_blocker() {
  if [ "$MODE" = diff ]; then echo "- $*" >>"$WORK/blockers.md"; else die "$* Nothing was changed."; fi
}

selected() { [ "$COMPONENT" = all ] || [ "$COMPONENT" = "$1" ]; }
needed() { grep -qx "$1" "$WORK/needed"; }
older_than() { [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | sort -V | head -1)" = "$1" ]; }

release_of() { case $1 in argocd) echo argocd ;; platform) echo glueops-platform ;; esac; }

diff_chart() { # argocd|platform version [hint for a failure]
  captain-utils "$1" diff --version "$2" -o json </dev/null >"$WORK/$1.json" 2>"$WORK/$1.log" ||
    die "The $1 diff failed: $(jq -r .error "$WORK/$1.json"). $1 was not upgraded.${3:-}"
}

# Compares the cluster with the pins. Writes $WORK/needed (components to upgrade), $WORK/table.md, $WORK/objects.md
# and $WORK/fingerprint, which changes when anything that was approved changes.
compare() {
  local rc=0 c meta status installed note
  : >"$WORK/needed"
  : >"$WORK/table.md"
  : >"$WORK/objects.md"
  : >"$WORK/fingerprint"
  : >"$WORK/blockers.md"

  # Exit code 1 is drift, anything higher is a failure.
  captain-utils crds check --version "$CRDS" -o json </dev/null >"$WORK/crds.json" 2>"$WORK/crds.log" || rc=$?
  [ $rc -le 1 ] || die "The CRD check failed: $(jq -r .error "$WORK/crds.json"). Nothing was changed."
  if selected crds; then
    if [ $rc = 1 ]; then
      echo crds >>"$WORK/needed"
      jq -r '"| crds | - | \(.version) | \(.new) new, \(.changed) changed |"' "$WORK/crds.json" >>"$WORK/table.md"
      jq -r '.differs[] | "- crds: `\(.)`"' "$WORK/crds.json" >>"$WORK/objects.md"
    else
      echo "| crds | - | $CRDS | no change |" >>"$WORK/table.md"
    fi
    jq -cS . "$WORK/crds.json" >>"$WORK/fingerprint"
  elif [ $rc = 1 ]; then
    upgrade_blocker "The CRDs on the cluster don't match $CRDS. Run this workflow with crds or all first."
  fi

  for c in argocd platform; do
    selected $c || continue
    local version=$ARGOCD
    [ $c = argocd ] || version=$PLATFORM

    meta=$(helm get metadata "$(release_of $c)" -n "$NAMESPACE" -o json) ||
      die "Could not read the $(release_of $c) release. This workflow only upgrades; do a first install from a codespace."
    status=$(jq -r .status <<<"$meta")
    installed=$(jq -r .version <<<"$meta")
    case $status in
      deployed | failed) ;;
      *) die "The $(release_of $c) release is $status: another upgrade is running or was interrupted. Nothing was changed. See 'When a step fails or is interrupted' in the captain-utils README." ;;
    esac

    diff_chart $c "$version" "$(! needed crds || echo " If it needs one of the new CRDs, run this workflow with crds first.")"
    jq -r .diff "$WORK/$c.json" | sha256sum >"$WORK/$c.sha256"
    echo "$c $version $(jq -c '[.revision, .status]' <<<"$meta") $(cat "$WORK/$c.sha256")" >>"$WORK/fingerprint"

    # A failed release already stores the new manifests, so its diff can be empty with the upgrade half done.
    note="$(jq -r .diffLines "$WORK/$c.json") diff lines"
    [ "$status" = deployed ] || note="$note, last upgrade failed"
    if [ "$(jq -r .changed "$WORK/$c.json")" = true ] || [ "$status" != deployed ] || [ "${installed#v}" != "${version#v}" ]; then
      echo $c >>"$WORK/needed"
    else
      note="no change"
    fi
    echo "| $c | $installed | ${version#v} | $note |" >>"$WORK/table.md"
    # Header lines only (namespace, name, kind): the lines under them hold values.
    jq -r .diff "$WORK/$c.json" | { grep -E '^[^ +-].* has (changed|been added|been removed):$' || true; } |
      sed -E "s/^(.*) has (been )?(changed|added|removed):$/- $c: \3 \`\1\`/" >>"$WORK/objects.md"
  done

  if needed argocd; then
    installed=$(helm get metadata glueops-platform -n "$NAMESPACE" -o json | jq -r '.version | ltrimstr("v")') || installed=0
    ! older_than "$installed" 0.79.0 ||
      upgrade_blocker "Argo CD needs platform v0.79.0 or later on the cluster first, or its URL answers 404. Run this workflow with crds, then platform, wait for the glueops-core-traefik-crds-and-middleware Application to sync, then run all."
  fi
  return 0
}

read_pins() {
  CRDS=$(pin platform_crds_version)
  ARGOCD=$(pin argocd_helm_chart_version)
  PLATFORM=$(pin glueops_platform_helm_chart_version)
}

blockers() {
  [ -s "$WORK/blockers.md" ] || return 0
  printf '\n**An upgrade would stop here:**\n\n'
  cat "$WORK/blockers.md"
}

table() {
  printf '\n| Component | %s |\n|---|%s|\n' "$1" "$2"
  cat "$3"
}

plan() {
  local max=200 total names
  case ${MODE:-} in diff | upgrade) ;; *) die "Unknown mode '${MODE:-}': use diff or upgrade. Nothing was changed." ;; esac
  check_pins_are_current
  read_pins
  connect
  compare

  if ! [ -s "$WORK/needed" ]; then
    echo "changed=false" >>"$GITHUB_OUTPUT"
    summary "**Nothing to do.** These already match their pins on $FQDN:"
    summary "$(table 'Installed | Pinned | Change' '---|---|---' "$WORK/table.md")"
    summary "$(blockers)"
    return
  fi

  names=$(paste -sd, "$WORK/needed" | sed 's/,/, /g')
  total=$(wc -l <"$WORK/objects.md")
  {
    if [ "$MODE" = diff ]; then
      echo "**An upgrade would change $names on $FQDN.** This was only a diff: nothing was changed."
    else
      echo "Upgrade **$FQDN**, started by $GITHUB_TRIGGERING_ACTOR from commit ${GITHUB_SHA:0:7}. **Nothing has changed yet.**"
    fi
    table 'Installed | Pinned | Change' '---|---|---' "$WORK/table.md"
    blockers
    if [ "$total" -gt 0 ]; then
      printf '\n<details><summary>Changed objects (%s)</summary>\n\n' "$total"
      # Removals first.
      { grep ': removed ' "$WORK/objects.md" || true; grep -v ': removed ' "$WORK/objects.md" || true; } |
        head -n "$max" || true
      [ "$total" -le "$max" ] || echo "- ... and $((total - max)) more"
      printf '\n</details>\n'
    fi
    echo
    echo "The full diff can contain credentials, so it isn't shown here. To read it, run this from a codespace connected to the cluster:"
    echo '```'
    ! needed crds || echo "captain-utils crds check --version $CRDS"
    ! needed argocd || echo "captain-utils argocd diff --version $ARGOCD"
    ! needed platform || echo "captain-utils platform diff --version $PLATFORM"
    echo '```'
    if [ "$MODE" = diff ]; then
      echo "To install these, run this workflow again with mode \`upgrade\`."
    else
      echo "Comment only \`approve\` or \`deny\`, with no other text. Closing this issue does not cancel the run. It expires after 60 minutes."
      echo
      echo "Steps run in the order above and stop at the first failure. Nothing is rolled back automatically."
    fi
  } >"$WORK/report.md"
  if [ "$MODE" = diff ]; then
    cat "$WORK/report.md" >>"$GITHUB_STEP_SUMMARY"
    return
  fi

  # Kept to compare against after the approval.
  cp "$WORK/fingerprint" "$APPROVED/fingerprint"
  cp "$WORK/report.md" .captain-upgrade-approval.md
  {
    echo "changed=true"
    echo "title=Approve upgrade: $FQDN ($names)"
  } >>"$GITHUB_OUTPUT"
  echo "::notice::Waiting for $GITHUB_TRIGGERING_ACTOR to approve: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/issues"
}

# Runs captain-utils so that cancelling the run lets it record the failure. Killed outright, Helm stays locked in
# pending-upgrade. bash would otherwise hold the signal until the command ends.
run_captain_utils() { # output-file args...
  local out=$1 pid rc=0
  shift
  captain-utils "$@" </dev/null >"$out" 2>"$out.log" &
  pid=$!
  trap 'kill -TERM "$pid" 2>/dev/null || true' INT TERM
  wait "$pid" || rc=$?
  # A trapped signal ends the first wait early.
  while kill -0 "$pid" 2>/dev/null; do wait "$pid" || rc=$?; done
  trap - TERM
  trap 'exit 130' INT
  return "$rc"
}

result() { echo "| $1 | $2 |" >>"$WORK/results.md"; }

upgrade_chart() { # argocd|platform version
  # The CRDs applied just before can change what a chart renders.
  if needed crds; then
    diff_chart "$1" "$2"
    jq -r .diff "$WORK/$1.json" | sha256sum | cmp -s - "$WORK/$1.sha256" ||
      die "The $1 changes differ from what was approved now that the CRDs are upgraded. $1 was not upgraded. Start a new run."
  fi
  CURRENT=$1
  run_captain_utils "$WORK/out.json" "$1" upgrade --version "$2" --yes -o json --no-diff ||
    die "The $1 upgrade failed: $(jq -r .error "$WORK/out.json")"
  result "$1" "$(jq -r '"\(.action) to \(.version) (revision \(.revision))"' "$WORK/out.json")"
}

wait_for_argocd() {
  local workload workloads
  workloads=$(kubectl -n "$NAMESPACE" get deploy,sts -l app.kubernetes.io/part-of=argocd -o name) && [ -n "$workloads" ] ||
    die "Could not check whether Argo CD is ready."
  for workload in $workloads; do
    kubectl -n "$NAMESPACE" rollout status "$workload" --timeout=10m ||
      die "Argo CD is not ready: $workload did not finish rolling out."
  done
}

finish_upgrade() {
  local c
  while read -r c; do
    grep -q "^| $c |" "$WORK/results.md" || {
      if [ "$c" = "${CURRENT:-}" ]; then result "$c" "FAILED or interrupted"; else result "$c" "not started"; fi
    }
  done <"$WORK/needed"
  if [ -n "${CURRENT:-}" ]; then
    summary "$(table 'Result' '---' "$WORK/results.md")"
    [ -n "${DONE:-}" ] || summary "
The run did not finish. Nothing was rolled back. Fix the cause, then start a new run: finished components are skipped. If a release is locked, see 'When a step fails or is interrupted' in the captain-utils README."
  fi
}

upgrade() {
  local apps
  [ "${MODE:-}" = upgrade ] || die "The upgrade step runs only in mode upgrade. Nothing was changed."
  : >"$WORK/results.md"
  : >"$WORK/needed"
  trap finish_upgrade EXIT
  check_pins_are_current
  read_pins
  connect
  compare
  cmp -s "$WORK/fingerprint" "$APPROVED/fingerprint" ||
    die "The cluster changed after the approval request. Nothing was upgraded. Start a new run."

  if needed crds; then
    CURRENT=crds
    run_captain_utils "$WORK/out.json" crds apply --version "$CRDS" --yes -o json --summary ||
      die "Applying the CRDs failed: $(jq -r '[.error, (.failed[]? | .name + ": " + .error)] | join("; ")' "$WORK/out.json")"
    result crds "$(jq -r '"\(.appliedCount) applied, \(.unchangedCount) unchanged"' "$WORK/out.json")"
  fi
  if needed argocd; then
    upgrade_chart argocd "$ARGOCD"
    wait_for_argocd
  fi
  if needed platform; then
    # Also when Argo CD needed no upgrade: the previous run may have stopped because it was not ready.
    wait_for_argocd
    upgrade_chart platform "$PLATFORM"
  fi

  DONE=1
  summary "**Upgraded on $FQDN: $(paste -sd, "$WORK/needed" | sed 's/,/, /g').**"
  apps=$(kubectl -n "$NAMESPACE" get applications.argoproj.io -o json |
    jq -r '.items[] | select(.status.sync.status != "Synced" or .status.health.status != "Healthy")
      | "- `\(.metadata.name)`: \(.status.sync.status // "Unknown"), \(.status.health.status // "Unknown")"') || apps="- could not be read"
  if [ -n "$apps" ]; then
    summary "
Argo CD may still be syncing. Applications that were not Synced and Healthy right after the upgrade:
$apps"
  fi
}

case ${1:-} in
  plan) plan ;;
  upgrade) upgrade ;;
  *)
    echo "usage: captain-upgrade.sh plan|upgrade" >&2
    exit 2
    ;;
esac
