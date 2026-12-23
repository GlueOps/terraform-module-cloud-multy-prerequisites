#!/usr/bin/env bash
# Checks the captain upgrade caller against GlueOps/github-actions-captain-upgrade at the commit it pins:
# actionlint with the pinned workflow (inputs, secrets), the same permissions as its job, and no drift from that
# repo's examples/captain-upgrade.yml. Also checks that the pinned codespaces release has the slim image the workflow
# runs. Needs docker. CI: .github/workflows/captain-upgrade-caller.yml.
set -euo pipefail
cd "$(dirname "$0")/.."

t=modules/captain-cluster/templates/captain-upgrade.yml
repo=GlueOps/github-actions-captain-upgrade
uses=$repo/.github/workflows/captain-upgrade.yml
actionlint=rhysd/actionlint@sha256:b1934ee5f1c509618f2508e6eb47ee0d3520686341fec936f3b79331f9315667 # 1.7.12
yq=mikefarah/yq@sha256:fa87b3ad7c976c0bed64906caf15d7038da29b47d70259a613aa7694de6dc71b # 4.55.1

ref=$(sed -n "s#.*uses: $uses@\([0-9a-f]\{40\}\) .*#\1#p" "$t")
[ -n "$ref" ] || { echo "::error::$t has no commit SHA pin for $uses"; exit 1; }

# Under the repo, not /tmp: a Docker daemon on the host (devcontainers) only sees paths that exist there too.
d=$(mktemp -d "$PWD/.lint-caller.XXXXXX")
trap 'rm -rf "$d"' EXIT
mkdir -p "$d/.github/workflows" "$d/.git" # actionlint finds the project by its .git
raw=https://raw.githubusercontent.com/$repo/$ref
curl -fsSL -o "$d/.github/workflows/captain-upgrade.yml" "$raw/.github/workflows/captain-upgrade.yml"
curl -fsSL -o "$d/example.yml" "$raw/examples/captain-upgrade.yml"
curl -fsSL -o "$d/.github/actionlint.yaml" "$raw/.github/actionlint.yaml" # its runner labels
sed "s#uses: $uses@$ref.*#uses: ./.github/workflows/captain-upgrade.yml#" "$t" >"$d/.github/workflows/caller.yml"
chmod -R a+rX "$d" # the actionlint image runs as a non-root user

docker run --rm -v "$d:/w" -w /w "$actionlint"

yq() { docker run --rm -i -v "$PWD:$PWD" -w "$PWD" "$yq" "$@"; }
job=$(yq -o json -I0 '.jobs.captain-upgrade.permissions | sort_keys(.)' "$d/.github/workflows/captain-upgrade.yml")
caller=$(yq -o json -I0 '.permissions | sort_keys(.)' "$t")
[ "$job" = "$caller" ] || { echo "::error::$t grants $caller; the workflow's job asks for $job"; exit 1; }

# The template is a copy of the example: only its leading comments and the pin may differ.
body() { awk 'h || !/^#/ { h = 1; print }' "$1" | grep -v "uses: $uses@"; }
if ! diff -u <(body "$d/example.yml") <(body "$t") >"$d/drift"; then
  cat "$d/drift"
  echo "::error::$t has drifted from $repo examples/captain-upgrade.yml at $ref: copy the example's changes in"
  exit 1
fi

image=ghcr.io/glueops/codespaces:$(sed -n 's/^ *codespace_version *= "\([^"]*\)".*/\1/p' modules/captain-cluster/platform-versions.tf)-slim
docker manifest inspect "$image" >/dev/null || {
  echo "::error::Could not find $image: captain upgrades run it, so codespace_version must be a release with a published slim image"
  exit 1
}
echo "ok: $t matches $repo at $ref, and $image exists"
