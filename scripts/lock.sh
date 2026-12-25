#!/bin/sh
# Regenerates the captain lock files in modules/captain-cluster/lockfiles. Run with OpenTofu (CI: .github/workflows/provider-lock.yml).
# They are committed as terraform.lock.hcl, without the leading dot: when a tenant calls this repo
# more than once with the same ref, tofu init copies the first download for the others and the copy
# skips dot files, so file() on a .terraform.lock.hcl fails there. tofu only reads and writes
# .terraform.lock.hcl, so each one is copied to that name for the run and moved back after.
set -eu
cd "$(dirname "$0")/.."
lockfiles=modules/captain-cluster/lockfiles

for dir in kubernetes vault-configuration gluekube-aws gluekube-hetzner gluekube-incus gluekube-proxmox; do
  echo "== $dir"
  lock="$lockfiles/$dir/terraform.lock.hcl"
  tofu_lock="$lockfiles/$dir/.terraform.lock.hcl"
  rm -f "$tofu_lock"
  if [ -f "$lock" ]; then cp "$lock" "$tofu_lock"; fi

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

  mv "$tofu_lock" "$lock"
done
