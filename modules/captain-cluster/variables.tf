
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
  description = "Full definition of each cluster environment: name, GitHub OAuth/App credentials for dex and the tenant org, ingress/traefik/nginx toggles, storage sizing, object-storage config for the monitoring stack (loki_storage / thanos_storage / tempo_storage as YAML strings), vault policy mappings, argocd RBAC, and optional gluekube provider/waggle credentials. Migrated tenants pass a single-element list per module instantiation."
  type = list(object({
    environment_name                        = string
    host_network_enabled                    = bool
    traefik_enable_internal_lb              = optional(bool, false)
    traefik_enable_public_lb                = optional(bool, true)
    nginx_enable_public_lb                  = optional(bool, true)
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
    # Object storage for the monitoring stack (GlueOps/k8s-monitoring-helm via the platform chart). Each is a YAML
    # document at any indentation (the platform chart normalises it); credentials for a bucket you provision outside
    # this module (e.g. Hetzner Object Storage). Shapes:
    #   loki_storage:   https://grafana.com/docs/loki/latest/configure/#storage_config
    #                   bucketNames: {chunks, ruler, admin}, type: s3, s3: {s3, endpoint, region, accessKeyId, secretAccessKey, s3ForcePathStyle, insecure}
    #   thanos_storage: https://thanos.io/tip/thanos/storage.md/
    #                   type: s3, config: {bucket, endpoint, access_key, secret_key}
    #   tempo_storage:  https://grafana.com/docs/tempo/latest/configuration/#storage
    #                   backend: s3, s3: {bucket, endpoint, access_key, secret_key, insecure}
    # The strings go through yamldecode (YAML 1.2): quote any scalar that could read as a number or boolean
    # (a bucket "0123" becomes 123, "1e5" becomes 100000, "no" becomes false).
    loki_storage         = string
    thanos_storage       = string
    tempo_storage        = string
    argocd_rbac_policies = string
    provider_credentials = optional(map(any), null)
    waggle_credentials = optional(object({
      waggle_endpoint      = string
      waggle_api_key       = string
      waggle_datacenter_id = string
    }), null)
    # CPU and memory per container of the monitoring stack, per replica. Set only what differs, such as
    #   monitoring_resources = { thanos = { receive = { memory_request = "4Gi", memory_limit = "8Gi" } } }
    # Keep each request at or below its limit, also when one of them is a default. Kubernetes rejects the pod otherwise, and for
    # Alertmanager and the Thanos Ruler the chart does not render (memory) or the running pods are deleted (CPU).
    # Defaults: `monitoring_resources` in https://github.com/GlueOps/k8s-monitoring-helm/blob/main/apps/values.yaml
    monitoring_resources = optional(object({
      prometheus = optional(object({
        alertmanager       = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        config_reloader    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        operator           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        kube_state_metrics = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        node_exporter      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      thanos = optional(object({
        query          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        compactor      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        store_gateway  = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        receive        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        receive_router = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        ruler          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      grafana = optional(object({
        admin             = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        dev               = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        dashboard_sidecar = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      loki = optional(object({
        distributor      = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        ingester         = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        pattern_ingester = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        querier          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        query_frontend   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        query_scheduler  = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        index_gateway    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        compactor        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        ruler            = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        gateway          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        gateway_exporter = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        canary           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        chunks_cache     = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        results_cache    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        cache_exporter   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        rules_sidecar    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      tempo = optional(object({
        distributor       = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        block_builder     = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        live_store        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        metrics_generator = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        querier           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        query_frontend    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        backend_scheduler = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        backend_worker    = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        gateway           = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        cache             = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      kafka = optional(object({
        broker          = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        restart_clients = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
      otel = optional(object({
        collector        = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        operator         = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        ip_agg_streams   = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
        target_allocator = optional(object({ cpu_request = optional(string), cpu_limit = optional(string), memory_request = optional(string), memory_limit = optional(string) }))
      }))
    }))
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

  # The three storage strings must be non-empty YAML mappings: a list, a bare scalar, an empty string or invalid YAML
  # would otherwise either fail deep inside the platform chart module with a message that names no field, or be
  # accepted silently and land as `storage: [...]` in platform.yaml. The messages never echo the value (it holds keys).
  validation {
    condition     = alltrue([for e in var.cluster_environments : try(length(keys(yamldecode(e.loki_storage))) > 0, false)])
    error_message = "cluster_environments[*].loki_storage must be a non-empty YAML mapping (bucketNames / type / s3); it is empty, not valid YAML, or a list/scalar."
  }
  validation {
    condition     = alltrue([for e in var.cluster_environments : try(length(keys(yamldecode(e.thanos_storage))) > 0, false)])
    error_message = "cluster_environments[*].thanos_storage must be a non-empty YAML mapping (type / config); it is empty, not valid YAML, or a list/scalar."
  }
  validation {
    condition     = alltrue([for e in var.cluster_environments : try(length(keys(yamldecode(e.tempo_storage))) > 0, false)])
    error_message = "cluster_environments[*].tempo_storage must be a non-empty YAML mapping (backend / s3); it is empty, not valid YAML, or a list/scalar."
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
