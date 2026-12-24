# placeholder_repo_name

_Welcome to the tenant repository, used to manage a kubernetes deployment with the GlueOps Platform!_

## Overview
This README will outline the steps required to:

1. Create the necessary Accounts/Projects/Credentials to deploy kubernetes.
2. Deploy Kubernetes in the desired cloud. 
3. Deploy the GlueOps Platform (including ArgoCD) on the Kubernetes Cluster.
4. Tear down the cluster when it is no longer needed.

<br /><br />
## Prerequisites (not k3d)

1. User account in the desired cloud with necessary permissions to create Service Users capable of deploying a Kubernetes cluster.
2. Create a new Cloud Development Environment (CDE) using `@GlueOps` in slack
3. This repository, `placeholder_repo_name`, cloned into the CDE. Once the CDE is created, the repo can be cloned using 

```sh
gh repo clone placeholder_github_owner/placeholder_repo_name
```

<br /><br />

## Select a Cloud and Deploy K8s
- [Deploy kubernetes (e.g. AWS/GCP/K3ds/Kubeadm/etc.)](https://glueops.getoutline.com/doc/k8s-cluster-setup-ZSRoUPqfM2)

The `.terraform.lock.hcl` files in `terraform/vault/configuration` and in your cluster's module folder (`terraform/kubernetes` for EKS, `terraform/gluekube` for GlueKube clusters; k3d has none) pin provider versions and are managed by your tenant repository: every tenant apply overwrites them, so don't commit `tofu init -upgrade` changes. If a `git pull` refuses to overwrite an untracked local `.terraform.lock.hcl`, delete it and pull again; if it refuses because of local changes to one, run `git checkout HEAD -- <path>` and pull again. Keep the module versions in `terraform/kubernetes/main.tf` and `terraform/gluekube/main.tf` on the ones your tenant's release locks, or `tofu init` fails with a lock mismatch.

The `version_manifest.tf` file in `terraform/kubernetes`, `terraform/vault/configuration` and `terraform/gluekube` is managed by your tenant repository too. It records the module and provider versions the folder applied in its state (`terraform_data.manifest`), so run `tofu init` again after it first appears or changes.

placeholder_gluekube_openbao<br /><br />

## Upgrading from GitHub Actions (GlueKube and EKS clusters)

GlueKube (kubeadm) and EKS clusters can be upgraded without a CDE: open **Actions** -> **Captain upgrade** -> **Run workflow** on `main`, and pick `gluekube` or `aws-eks` as the cluster type.
It compares the cluster with the versions pinned in `VERSIONS/glueops.yaml`. The workflow comes from
[GlueOps/github-actions-captain-upgrade](https://github.com/GlueOps/github-actions-captain-upgrade). Before your first
upgrade, and after a failed or cancelled one, read [What to know](https://github.com/GlueOps/github-actions-captain-upgrade#what-to-know) in its README.

* The mode is `diff` by default: the run log shows what an upgrade of `all` (or the chosen component) would change, and
  nothing is installed. The diff can contain credentials from the Helm values, so keep the captain repository private.
* With mode `upgrade`, pick one component: `crds`, `argocd`, `platform`, or on EKS, `calico`. The run shows its diff and opens an issue; whoever
  started the run comments `approve` or `deny` there before it times out. Nothing changes on the cluster before that.
* Wait for a running tenant apply to finish first: it writes the pins and values one file at a time.
* GlueKube needs the `AUTOGLUE_API_KEY` secret (an AutoGlue API key that can see this cluster's organization) and the
  `AUTOGLUE_ENDPOINT` variable (the AutoGlue API URL, `https://<host>/api/v1`), set in the captain organization or repository.
* EKS needs `region`, `iam_role_to_assume` and `iam_role_external_id` (EKS module v0.57.0 or newer) in
  `terraform/kubernetes/main.tf` on `main`, and a role for this
  repository in the AWS hub account. See [EKS captains](https://github.com/GlueOps/github-actions-captain-upgrade#eks-captains), and
  [Calico](https://github.com/GlueOps/github-actions-captain-upgrade#calico) before you upgrade it.
* For a first install, use the steps below.

<br /><br />

## Deploying GlueOps the Platform

All platform components are installed from this repository with `captain-utils`, the menu-driven tool
shipped in the CDE. It reads every version it installs from `VERSIONS/glueops.yaml` in this repository,
so you never type a version in the steps below.

* Your CDE must run codespace version `placeholder_codespace_version` (the `codespace_version` pinned in
  `VERSIONS/glueops.yaml`); `captain-utils menu` checks the image version on start and asks you to confirm before continuing on a mismatch.
* Run `captain-utils menu` from the root of your clone of this repository, then pick the
  menu items below in this exact order. Pick the pinned version when an item asks for one. Each item shows what it
  is about to change and asks for confirmation when there are changes (the `crds` step applies without a prompt when nothing changed, to record ownership of the CRDs).

1. Apply the platform CRDs: `captain-utils menu` -> `crds`
    * Applies the GlueOps/platform-crds bundle at the `platform_crds_version` pinned in `VERSIONS/glueops.yaml`
      (every CRD the platform needs, including ArgoCD's own) with `kubectl apply --server-side`.
    * Review the diff (on a fresh cluster every CRD is new), then confirm.

2. Deploy ArgoCD: `captain-utils menu` -> `argocd`
    * Runs `helm diff` and, after confirmation, `helm upgrade --install` of the ArgoCD chart at the
      `argocd_helm_chart_version` pinned in `VERSIONS/glueops.yaml`, using `argocd.yaml` (which carries the
      `argocd_app_version` image tag).
    * Ensure all ArgoCD services are available and running before proceeding to the next step.
    * **Upgrading an existing cluster? Run step 4 first.** From `docs-argocd` **v0.21.0**,
      `argocd.yaml` routes through Traefik middlewares that the GlueOps platform chart only ships
      from **v0.79.0**, so on an upgrade this step can land before they exist. Traefik drops a
      router whose middleware is missing, which makes `argocd.placeholder_repo_name` answer 404 --
      the browser UI as well as the CLI -- until ArgoCD has synced the platform chart's
      `glueops-core-traefik-crds-and-middleware` Application. Step 4 only creates that
      Application; the middlewares arrive with its sync-waves, so the outage outlasts the
      `helm upgrade` itself. Nothing is exposed by this (the route is removed, so no
      unauthenticated request reaches ArgoCD) and it clears once that Application syncs, but the
      outage is avoidable. On a **fresh** cluster keep the order below: nothing is serving yet,
      and ArgoCD has to exist before the platform chart's Applications can sync.

3. Re-apply the platform CRDs: `captain-utils menu` -> `crds`
    * Recreates anything the ArgoCD Helm release removed. This normally reports "No CRD content changes …
      applying to record ownership" and finishes without a prompt.

4. Deploy the GlueOps Platform: `captain-utils menu` -> `glueops-platform`
    * Runs `helm diff` and, after confirmation, `helm upgrade --install` of the GlueOps platform chart
      `placeholder_glueops_platform_version` (the `glueops_platform_helm_chart_version` pinned in
      `VERSIONS/glueops.yaml`) using `platform.yaml`.
    * [Configure Vault](https://github.com/GlueOps/terraform-module-kubernetes-hashicorp-vault-configuration)

5. Access Cluster services
    * [Cluster Info](https://cluster-info.placeholder_repo_name): https://cluster-info.placeholder_repo_name
    * [ArgoCD](https://argocd.placeholder_repo_name): https://argocd.placeholder_repo_name
    * [Valult](https://vault.placeholder_repo_name): https://vault.placeholder_repo_name
    * [Grafana](https://grafana.placeholder_repo_name): https://grafana.placeholder_repo_name
    * Command line (`argocd`, `bao`): [GlueOps/toolbox](https://github.com/GlueOps/toolbox) --
      `./toolbox up placeholder_repo_name`, then `./toolbox argocd app list` or
      `./toolbox bao kv get secret/my-app`. Needs glueops-platform >= `v0.79.0` and `docs-argocd`
      >= `v0.21.0`; `bao` additionally needs the vault configuration module at >= `v0.15.0`, which
      creates the OpenBao roles the CLI logs in through. Everything above sits behind
      oauth2-proxy, which expects a browser session cookie; toolbox handles the token and the
      headers so the CLIs behave normally. You do not need `kubectl` or cluster access to use it.

<br /><br />

## Using the GlueOps Platform with an Example Tenant

This cluster has been deployed for the environment: `placeholder_cluster_environment` belonging to the tenant: `placeholder_tenant_key`.<br />To deploy tenant applications, ArgoCD will look for a `deployment-configurations` repository at `git@github.com:placeholder_tenant_github_org_name/deployment-configurations.git`, a repository which contains configurations for tenant applications to deploy.
<br /><br />As of this version, the `deployment-configurations` repository is not created automatically and must be deployed manually to test tenant functionality.<br /><br />An [example deployment-configurations repository](https://github.com/GlueOps/deployment-configurations) can be found in the GlueOps organization and [documentation covering its usage](https://docs.glueops.dev/glueops-platform-administrator/configuration/glueops-deployment-configuration) is available in the GlueOps docs.<br />
In addition to creating the `deployment-configurations` repository, you must install the applicable github application that was used for this cluster deployment.

<br /><br />

