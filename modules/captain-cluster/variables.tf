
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
      calico_network_calico_cidr           = string
      network_service_cidr                 = optional(string)
      calico_node_address_autodetection_v4 = optional(string)
    }), null)
    argocd_rbac_policies = string
    provider_credentials = optional(map(any), null)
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
    condition     = alltrue([for env in var.cluster_environments : env.kubeadm_cluster || env.cluster_metadata != null])
    error_message = "cluster_metadata (with calico_network_calico_cidr) is required when kubeadm_cluster is false: it is used to generate calico.yaml in the captain repo."
  }

  validation {
    condition     = alltrue([for env in var.cluster_environments : !env.kubeadm_cluster || try(env.cluster_metadata.network_service_cidr != null, false)])
    error_message = "cluster_metadata with calico_network_calico_cidr and network_service_cidr is required when kubeadm_cluster is true: it is passed to the gluekube tfvars as calico_config."
  }
}

locals {
  environment_map      = { for env in var.cluster_environments : env.environment_name => env }
  cluster_environments = toset(keys(local.environment_map))
}

locals {
  record_ttl     = "60"
  ns_record_type = "NS"
  bucket_name    = "glueops-tenant-${var.tenant.tenant_key}"
}
