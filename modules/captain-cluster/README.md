<!-- BEGIN_TF_DOCS -->
# captain-cluster

Everything scoped to one cluster environment: the cluster Route53 zone with
DNSSEC, per-cluster IAM, the captain repository and its generated files, and
**every platform version pin** (`platform-versions.tf`). Instantiate once per
cluster environment; the `?ref=` on each block is that cluster's independent
version knob. See [docs/migration/MIGRATION.md](../../docs/migration/MIGRATION.md).

## Providers the caller must pass

| Provider | Used for |
|----------|----------|
| `aws.clientaccount` | cluster zone + DNSSEC, delegation records into the parent zone, per-cluster IAM |
| `aws.primaryregion` / `aws.replicaregion` | the loki S3 bucket and its replication |
| `github` (default, inherited) | the captain repository and its generated files — configure `provider "github"` at the root |
| `random` (default) | dex/grafana passwords and name uuids |

`tls`, `local`, and `http` are also pulled in by nested modules but need no
configuration — empty default configs are auto-created for them.

## Captain lock files

The captain repository gets a `.terraform.lock.hcl` in `terraform/vault/configuration`, and in the folder of the module its `cluster_metadata.cloud` uses: `terraform/kubernetes` for `eks` (from `lockfiles/kubernetes`), `terraform/gluekube` for `aws`, `hetzner` or `proxmox` (from `lockfiles/gluekube-<cloud>`), neither for `k3d`. Each is copied from `lockfiles/<dir>/terraform.lock.hcl` (stored without the leading dot, because `tofu init` drops dot files from the copies it makes when a tenant calls this repo more than once with the same ref). Each `lockfiles/<dir>/main.tf` is a stand-in that calls the module the captain uses, so its lock has exactly the providers that module needs and `tofu init` in the captain leaves it unchanged; the generated vault `main.tf` reuses the vault stand-in's source.

### Bumping a module or provider pin

Provider versions are pinned inside the modules, not here, so a provider bump starts in the module: release a new tag of it, then bump the stand-in.

| Stand-in | Module | Captain folder |
|---|---|---|
| `lockfiles/kubernetes` | terraform-module-cloud-aws-kubernetes-cluster | `terraform/kubernetes` |
| `lockfiles/gluekube-aws` | opentofu-module-GlueKube-AWS | `terraform/gluekube` |
| `lockfiles/gluekube-hetzner` | opentofu-module-GlueKube-HetznerCloud | `terraform/gluekube` |
| `lockfiles/gluekube-proxmox` | opentofu-module-GlueKube-Proxmox | `terraform/gluekube` |
| `lockfiles/vault-configuration` | terraform-module-kubernetes-hashicorp-vault-configuration | `terraform/vault/configuration` |

1. Change the `?ref=` in the stand-in's `main.tf` to the new release tag (Renovate opens these PRs). `provider-lock.yml` pushes the regenerated lock to the PR (local command in `AGENTS.md`). On a Renovate PR it runs only after a maintainer pushes a commit, because Renovate's commits skip CI.
2. If the lock changed: the vault `main.tf` follows the stand-in on the next tenant apply, but the `main.tf` in `terraform/kubernetes` and `terraform/gluekube` belongs to the captain, so bump its `?ref=` to the same tag in every captain of that cloud, right after the tenant apply. Until then, if a provider version changed, `tofu init` fails on the lock mismatch; if providers were only added or removed, `tofu init` rewrites the lock and `-lockfile=readonly` fails.
3. Before releasing, point a nonprod tenant at the branch and apply, bump that captain's `main.tf` to the new tag, and run `tofu init -backend=false -lockfile=readonly` in the captain folder: it must pass.

## Captain version record

`terraform/kubernetes`, `terraform/vault/configuration` and `terraform/gluekube` each also get a `version_manifest.tf` (on every captain) that calls
[opentofu-module-version-manifest](https://github.com/GlueOps/opentofu-module-version-manifest),
so the captain's own state records the module and provider versions it applied.
The module adds no provider to the lock files. The file is
`templates/version_manifest.tf`, copied as is; the tenant-wide record is in
`tenant-base`.

## Captain upgrade workflow

GlueKube and EKS captains (not k3d) also get `.github/workflows/captain-upgrade.yml`, copied as it is
from `templates/`. It calls the reusable workflow in
[GlueOps/github-actions-captain-upgrade](https://github.com/GlueOps/github-actions-captain-upgrade),
pinned by commit SHA (Renovate bumps it); that repo's README describes the modes and inputs. It runs the
slim codespaces image of the captain's `codespace_version` (that README has the oldest supported version). GlueKube runs need the
`AUTOGLUE_API_KEY` secret and the `AUTOGLUE_ENDPOINT` variable, both set by hand in the captain organization or
repository. EKS runs need a role for the captain in the AWS hub account. The tenant GitHub token must be allowed to write workflows (`workflow` scope on a classic token, Workflows
write on a fine-grained token or app), or the tenant apply fails on this file.

## Removing a cluster

Delete the `cluster_<env>` module block first (or in the same PR), then remove
the environment from `environment_names` on the tenant\_base block. Shrinking
the list while the module block still exists fails its plan on purpose — the
covered-environments guard treats it as a missing entry.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws.clientaccount"></a> [aws.clientaccount](#provider\_aws.clientaccount) | n/a |
| <a name="provider_random"></a> [random](#provider\_random) | n/a |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_argocd_helm_values"></a> [argocd\_helm\_values](#module\_argocd\_helm\_values) | git::https://github.com/GlueOps/docs-argocd.git | v0.24.0 |
| <a name="module_captain_repository"></a> [captain\_repository](#module\_captain\_repository) | ../github-captain-repository/0.1.0 | n/a |
| <a name="module_captain_repository_files"></a> [captain\_repository\_files](#module\_captain\_repository\_files) | ../github-captain-repository-files/0.1.0 | n/a |
| <a name="module_generate_gluekube_creds"></a> [generate\_gluekube\_creds](#module\_generate\_gluekube\_creds) | ../gluekube/0.1.0 | n/a |
| <a name="module_glueops_platform_helm_values"></a> [glueops\_platform\_helm\_values](#module\_glueops\_platform\_helm\_values) | git::https://github.com/GlueOps/platform-helm-chart-platform.git | feat/otel-20260902 |
| <a name="module_glueops_platform_versions"></a> [glueops\_platform\_versions](#module\_glueops\_platform\_versions) | ../platform-chart-version/0.1.0 | n/a |
| <a name="module_loki_s3"></a> [loki\_s3](#module\_loki\_s3) | ../multy-s3-bucket/0.1.0 | n/a |
| <a name="module_tenant_cluster_versions"></a> [tenant\_cluster\_versions](#module\_tenant\_cluster\_versions) | ../kubernetes-versions/0.1.0 | n/a |
| <a name="module_tenant_readmes"></a> [tenant\_readmes](#module\_tenant\_readmes) | ../tenant-readme/0.1.0 | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_iam_access_key.certmanager_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.externaldns_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.loki_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.tls_cert_backup_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.tls_cert_restore_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.vault_init_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_access_key.vault_s3_backup_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_access_key) | resource |
| [aws_iam_policy.loki_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy.route53_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy.tls_cert_backup_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy.tls_cert_restore_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy.vault_init_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy.vault_s3_backup_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_user.certmanager_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.externaldns_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.loki_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.tls_cert_backup_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.tls_cert_restore_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.vault_init_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user.vault_s3_backup_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user) | resource |
| [aws_iam_user_policy_attachment.certmanager_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.externaldns_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.loki_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.tls_cert_backup_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.tls_cert_restore_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.vault_init_s3_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_iam_user_policy_attachment.vault_s3_backup_v2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_user_policy_attachment) | resource |
| [aws_route53_hosted_zone_dnssec.cluster_zones](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_hosted_zone_dnssec) | resource |
| [aws_route53_key_signing_key.cluster_zones](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_key_signing_key) | resource |
| [aws_route53_record.cluster_zone_dnssec_records](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.cluster_zone_ns_records](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.wildcard_for_apps](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_zone.clusters](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) | resource |
| [random_password.dex_argocd_client_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.dex_grafana_client_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.dex_oauth2_client_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.dex_oauth2_cookie_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.dex_vault_client_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.grafana_admin_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_uuid.certmanager_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.externaldns_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.loki_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.loki_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.route53_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.tls_cert_backup_s3_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.tls_cert_backup_s3_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.tls_cert_restore_s3_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.tls_cert_restore_s3_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.vault_init_s3_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.vault_init_s3_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.vault_s3_backup_v2_aws_iam_policy](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |
| [random_uuid.vault_s3_backup_v2_aws_iam_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/uuid) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_cluster_environments"></a> [cluster\_environments](#input\_cluster\_environments) | Full definition of each cluster environment: name, GitHub OAuth/App credentials for dex and the tenant org, ingress/traefik/nginx toggles, storage sizing, object-storage config for the monitoring stack (loki\_storage / thanos\_storage / tempo\_storage as YAML strings), vault policy mappings, argocd RBAC, and optional gluekube provider/waggle credentials. Migrated tenants pass a single-element list per module instantiation. | <pre>list(object({<br/>    environment_name                        = string<br/>    host_network_enabled                    = bool<br/>    traefik_enable_internal_lb              = optional(bool, false)<br/>    traefik_enable_public_lb                = optional(bool, true)<br/>    nginx_enable_public_lb                  = optional(bool, true)<br/>    vault_data_storage                      = optional(string, "10")<br/>    nginx_controller_replica_count          = optional(string, "2")<br/>    traefik_internal_lb_deployment_replicas = optional(string, "2")<br/>    traefik_public_lb_deployment_replicas   = optional(string, "2")<br/>    github_oauth_app_client_id              = string<br/>    github_oauth_app_client_secret          = string<br/>    github_tenant_app_id                    = string<br/>    github_tenant_app_installation_id       = string<br/>    github_tenant_app_b64enc_private_key    = string<br/>    admin_github_org_name                   = string<br/>    tenant_github_org_name                  = string<br/>    kubeadm_cluster                         = optional(bool, false)<br/>    vault_github_org_team_policy_mappings = list(object({<br/>      oidc_groups = list(string)<br/>      policy_name = string<br/>    }))<br/>    cluster_metadata = optional(object({<br/>      cloud                                = string           # kubeadm_cluster = false: "eks" or "k3d"; kubeadm_cluster = true: "aws", "hetzner" or "proxmox"<br/>      calico_network_calico_cidr           = optional(string) # required unless cloud = "k3d"<br/>      calico_node_address_autodetection_v4 = optional(string) # proxmox only, and required there<br/>    }), null)<br/>    # Object storage for the monitoring stack (GlueOps/k8s-monitoring-helm via the platform chart). Each is a YAML<br/>    # document at any indentation (the platform chart normalises it); credentials for a bucket you provision outside<br/>    # this module (e.g. Hetzner Object Storage). Shapes:<br/>    #   loki_storage:   https://grafana.com/docs/loki/latest/configure/#storage_config<br/>    #                   bucketNames: {chunks, ruler, admin}, type: s3, s3: {s3, endpoint, region, accessKeyId, secretAccessKey, s3ForcePathStyle, insecure}<br/>    #   thanos_storage: https://thanos.io/tip/thanos/storage.md/<br/>    #                   type: s3, config: {bucket, endpoint, access_key, secret_key}<br/>    #   tempo_storage:  https://grafana.com/docs/tempo/latest/configuration/#storage<br/>    #                   backend: s3, s3: {bucket, endpoint, access_key, secret_key, insecure}<br/>    # The strings go through yamldecode (YAML 1.2): quote any scalar that could read as a number or boolean<br/>    # (a bucket "0123" becomes 123, "1e5" becomes 100000, "no" becomes false).<br/>    loki_storage         = string<br/>    thanos_storage       = string<br/>    tempo_storage        = string<br/>    argocd_rbac_policies = string<br/>    provider_credentials = optional(map(any), null)<br/>    waggle_credentials = optional(object({<br/>      waggle_endpoint      = string<br/>      waggle_api_key       = string<br/>      waggle_datacenter_id = string<br/>    }), null)<br/>    # CPU and memory per container of the monitoring stack, per replica. Set only what differs, such as<br/>    #   monitoring_resources = { thanos = { receive = { memory_request = "4Gi", memory_limit = "8Gi" } } }<br/>    # Keep each request at or below its limit, also when one of them is a default. Kubernetes rejects the pod otherwise, and for<br/>    # Alertmanager and the Thanos Ruler the chart does not render (memory) or the running pods are deleted (CPU).<br/>    # Defaults: `monitoring_resources` in https://github.com/GlueOps/k8s-monitoring-helm/blob/main/apps/values.yaml<br/>    monitoring_resources = optional(object({<br/>      prometheus = optional(object({<br/>        alertmanager       = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        config_reloader    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        operator           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        kube_state_metrics = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        node_exporter      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      thanos = optional(object({<br/>        query          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        compactor      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        store_gateway  = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        receive        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        receive_router = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        ruler          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      grafana = optional(object({<br/>        admin             = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        dev               = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        dashboard_sidecar = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      loki = optional(object({<br/>        distributor      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        ingester         = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        pattern_ingester = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        querier          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        query_frontend   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        query_scheduler  = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        index_gateway    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        compactor        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        ruler            = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        gateway          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        gateway_exporter = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        canary           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        chunks_cache     = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        results_cache    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        cache_exporter   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        rules_sidecar    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      tempo = optional(object({<br/>        distributor       = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        block_builder     = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        live_store        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        metrics_generator = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        querier           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        query_frontend    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        backend_scheduler = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        backend_worker    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        gateway           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        cache             = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      kafka = optional(object({<br/>        broker          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        restart_clients = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>      otel = optional(object({<br/>        collector        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        operator         = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        ip_agg_streams   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>        target_allocator = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))<br/>      }))<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_tenant"></a> [tenant](#input\_tenant) | Shared tenant values produced by the tenant-base module (its captain\_cluster\_inputs output). | <pre>object({<br/>    tenant_key                                                 = string<br/>    tenant_account_id                                          = string<br/>    this_is_development                                        = string<br/>    primary_region                                             = string<br/>    backup_region                                              = string<br/>    github_owner                                               = string<br/>    parent_zone_id                                             = string<br/>    parent_zone_name                                           = string<br/>    management_tenant_dns_zone_name                            = string<br/>    dnssec_kms_key_arn                                         = string<br/>    s3_multi_region_access_point_arn                           = string<br/>    s3_multi_region_access_point_arn_for_object_level_policies = string<br/>    s3_primary_arn                                             = string<br/>    s3_replica_arn                                             = string<br/>    tls_cert_backup_s3_key_prefix                              = string<br/>    vault_backup_s3_key_prefix                                 = string<br/>    autoglue_credential_route53_id                             = string<br/>    # null when the tenant-base ref predates this attribute (supported skew);<br/>    # the covered-environments guard in dns.tf skips itself in that case<br/>    covered_environment_names = optional(list(string), null)<br/>  })</pre> | n/a | yes |
| <a name="input_tenant_secrets"></a> [tenant\_secrets](#input\_tenant\_secrets) | Shared tenant secrets produced by the tenant-base module (its captain\_cluster\_secrets output). | <pre>object({<br/>    autoglue_iam = object({<br/>      access_key_id     = string<br/>      secret_access_key = string<br/>    })<br/>    autoglue_credentials = optional(object({<br/>      autoglue_key        = string<br/>      autoglue_org_secret = string<br/>      base_url            = string<br/>    }))<br/>  })</pre> | n/a | yes |

## Outputs

No outputs.
<!-- END_TF_DOCS -->
