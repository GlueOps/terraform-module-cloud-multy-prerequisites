
variable "tenant" {
  description = "Shared tenant values produced by the tenant-base module (its captain_cluster_inputs output)."
  type = object({
    tenant_key                                                 = string
    tenant_account_id                                          = string
    this_is_development                                        = string
    primary_region                                             = string
    backup_region                                              = string
    github_owner                                               = string
    parent_zone_id                                             = string
    parent_zone_name                                           = string
    management_tenant_dns_zone_name                            = string
    dnssec_kms_key_arn                                         = string
    s3_multi_region_access_point_arn                           = string
    s3_multi_region_access_point_arn_for_object_level_policies = string
    s3_primary_arn                                             = string
    s3_replica_arn                                             = string
    tls_cert_backup_s3_key_prefix                              = string
    vault_backup_s3_key_prefix                                 = string
    autoglue_credential_route53_id                             = string
    # null when the tenant-base ref predates this attribute (supported skew);
    # the covered-environments guard in dns.tf skips itself in that case
    covered_environment_names = optional(list(string), null)
  })
  nullable = false
}

variable "tenant_secrets" {
  description = "Shared tenant secrets produced by the tenant-base module (its captain_cluster_secrets output)."
  type = object({
    autoglue_iam = object({
      access_key_id     = string
      secret_access_key = string
    })
    autoglue_credentials = optional(object({
      autoglue_key        = string
      autoglue_org_secret = string
      base_url            = string
    }))
  })
  sensitive = true
  nullable  = false
}



variable "cluster_environments" {
  description = "Full definition of each cluster environment: name, GitHub OAuth/App credentials for dex and the tenant org, ingress/traefik/nginx toggles, storage sizing, vault policy mappings, argocd RBAC, and optional gluekube provider/waggle credentials. Migrated tenants pass a single-element list per module instantiation."
  type = list(object({
    environment_name                        = string
    host_network_enabled                    = bool
    traefik_enable_internal_lb              = optional(bool, false)
    traefik_enable_public_lb                = optional(bool, true)
    nginx_enable_public_lb                  = optional(bool, true)
    prometheus_volume_claim_storage_request = optional(string, "50")
    vault_data_storage                      = optional(string, "10")
    nginx_controller_replica_count          = optional(string, "2")
    traefik_internal_lb_deployment_replicas = optional(string, "2")
    traefik_public_lb_deployment_replicas   = optional(string, "2")
    github_oauth_app_client_id              = string
    github_oauth_app_client_secret          = string
    github_tenant_app_id                    = string
    github_tenant_app_installation_id       = string
    github_tenant_app_b64enc_private_key    = string
    admin_github_org_name                   = string
    tenant_github_org_name                  = string
    kubeadm_cluster                         = optional(bool, false)
    vault_github_org_team_policy_mappings = list(object({
      oidc_groups = list(string)
      policy_name = string
    }))
    cluster_metadata = optional(object({
      cloud                                = string           # kubeadm_cluster = false: "eks" or "k3d"; kubeadm_cluster = true: "aws", "hetzner" or "proxmox"
      calico_network_calico_cidr           = optional(string) # required unless cloud = "k3d"
      calico_node_address_autodetection_v4 = optional(string) # proxmox only, and required there
    }), null)
    argocd_rbac_policies = string
    provider_credentials = optional(map(any), null)
    # OpenBao URL, for callers that store the gluekube_tfvars output there at gluekube_secret_path. Only changes
    # the captain's README.
    gluekube_openbao_address = optional(string, null)
    # Set to false once everyone reads the values from OpenBao, to delete terraform/gluekube/.tfvars from the
    # captain repository.
    gluekube_commit_tfvars = optional(bool, true)
    waggle_credentials = optional(object({
      waggle_endpoint      = string
      waggle_api_key       = string
      waggle_datacenter_id = string
    }), null)
  }))
  nullable = false

  validation {
    condition     = length(var.cluster_environments) == 1
    error_message = "captain-cluster manages exactly one cluster environment — instantiate the module once per cluster (module \"cluster_<env>\") with a single-element list. Per-cluster version pinning depends on this."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : env.cluster_metadata != null])
    error_message = "cluster_metadata is required: it sets the cloud and the Calico settings (calico.yaml for EKS, calico_config in terraform/gluekube/.tfvars for kubeadm clusters)."
  }

  validation {
    condition = alltrue([for env in var.cluster_environments : env.cluster_metadata == null || contains(
      env.kubeadm_cluster ? ["aws", "hetzner", "proxmox"] : ["eks", "k3d"],
      env.cluster_metadata.cloud
    )])
    error_message = "cluster_metadata.cloud must be \"eks\" or \"k3d\" when kubeadm_cluster is false, and \"aws\", \"hetzner\" or \"proxmox\" when kubeadm_cluster is true."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : env.cluster_metadata == null || env.cluster_metadata.cloud == "k3d" || env.cluster_metadata.calico_network_calico_cidr != null])
    error_message = "cluster_metadata.calico_network_calico_cidr is required for every cloud except k3d."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : env.cluster_metadata == null || (env.cluster_metadata.cloud == "proxmox") == (env.cluster_metadata.calico_node_address_autodetection_v4 != null)])
    error_message = "cluster_metadata.calico_node_address_autodetection_v4 is required when cloud is \"proxmox\" and not accepted for any other cloud."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : env.gluekube_openbao_address == null || (env.kubeadm_cluster && nonsensitive(env.provider_credentials != null))])
    error_message = "gluekube_openbao_address needs kubeadm_cluster = true and provider_credentials: without them there are no GlueKube values to store."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : env.gluekube_commit_tfvars != null && (env.gluekube_commit_tfvars || env.gluekube_openbao_address != null)])
    error_message = "gluekube_commit_tfvars = false needs gluekube_openbao_address: otherwise the captain has nowhere to read the GlueKube values from."
  }
}

locals {
  environment_map      = { for env in var.cluster_environments : env.environment_name => env }
  cluster_environments = toset(keys(local.environment_map))

  gluekube_secret_paths = { for name in keys(local.environment_map) : name => "${var.tenant.github_owner}/${var.tenant.parent_zone_name}/${name}/config" }
}

locals {
  record_ttl     = "60"
  ns_record_type = "NS"
  bucket_name    = "glueops-tenant-${var.tenant.tenant_key}"
}
