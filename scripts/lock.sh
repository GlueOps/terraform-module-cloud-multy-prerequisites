#!/bin/sh
# Regenerates the captain lock files in modules/captain-cluster/lockfiles. Run with OpenTofu (CI: .github/workflows/provider-lock.yml).
set -eu
cd "$(dirname "$0")/.."
lockfiles=modules/captain-cluster/lockfiles

for dir in kubernetes vault-configuration gluekube; do
  echo "== $dir"
  # Upgrade only when a pin no longer matches the lock, so unpinned providers don't drift.
  if ! out=$(tofu -chdir="$lockfiles/$dir" init -backend=false -input=false -no-color 2>&1); then
    # tofu wraps long error lines.
    case "$(printf '%s' "$out" | tr '\n' ' ')" in
      *"does not match configured version constraint"*)
        echo "A provider pin changed; upgrading the lock file"
        tofu -chdir="$lockfiles/$dir" init -upgrade -backend=false -input=false -no-color ;;
      *) printf '%s\n' "$out"; exit 1 ;;
    esac
  fi

  tofu -chdir="$lockfiles/$dir" providers lock -no-color \
    -platform=linux_amd64 -platform=linux_arm64 -platform=linux_386 -platform=linux_arm \
    -platform=darwin_amd64 -platform=darwin_arm64 \
    -platform=windows_amd64 -platform=windows_386
done
