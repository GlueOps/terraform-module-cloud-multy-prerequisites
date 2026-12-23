### GlueKube credentials

%{ if commit_tfvars ~}
The values `terraform/gluekube/variables.tf` declares are now in OpenBao too. `terraform/gluekube/.tfvars` has the same values and still works, but it will be removed, so switch to the commands below.
%{ else ~}
The values `terraform/gluekube/variables.tf` declares are in OpenBao, not in this repository. Don't save them to a file here.
%{ endif ~}

Log in to OpenBao. This prints a link to open in your browser. The token stays in this shell and isn't saved to disk:

```bash
export BAO_ADDR=${address}
export BAO_TOKEN="$(
  bao login -method=oidc -no-store -field=token \
    role=headless \
    callbackmode=device \
    skip_browser=true
)"
```

Then pass the values straight to `tofu`. Use the same `-var-file` with `plan`, `apply` and `destroy`:

```bash
cd terraform/gluekube
tofu plan -var-file=<(bao kv get -mount=secret -field=tfvars ${path})
```

This needs `bash` or `zsh`. If `tofu` says required variables have no value, or asks for them, `bao` couldn't read the secret: log in again. A saved plan (`-out`) contains the credentials, so don't commit it.

