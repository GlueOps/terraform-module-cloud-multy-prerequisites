variable "provider_credentials" {
  description = "Provider credentials for a cloud provider"
  type = map(string)
}

variable "autoglue_cluster_name" {
  description = "Name of the AutoGlue cluster"
  type        = string
}


variable "autoglue_key" {
  description = "AutoGlue API key"
  type        = string
  sensitive   = true
}

variable "autoglue_org_secret" {
  description = "AutoGlue organization secret"
  type        = string
  sensitive   = true
}

variable "autoglue_base_url" {
  description = "AutoGlue API base URL"
  type        = string
}

variable "aws_access_key_id" {
  description = "AWS access key ID for Route53"
  type        = string
  sensitive   = true
}

variable "aws_secret_access_key" {
  description = "AWS secret access key for Route53"
  type        = string
  sensitive   = true
}

variable "route53_region" {
  description = "AWS region for Route53"
  type        = string
}

variable "domain_name" {
  description = "Domain name for the cluster"
  type        = string
}

variable "route53_zone_id" {
  description = "Route53 hosted zone ID"
  type        = string
}

variable "autoglue_credentials_id" {
  type = string
  description = "autoglue credentials_id"
}

%{ if include_waggle_credentials ~}
variable "waggle_endpoint" {
  description = "Waggle API endpoint URL"
  type        = string
}

variable "waggle_api_key" {
  type    = string
}

variable "waggle_datacenter_id" {
  description = "Waggle datacenter identifier"
  type        = string
}
%{ endif ~}
%{ if include_calico_config ~}

variable "calico_config" {
  description = "Calico network settings for this cluster (multy-managed)"
  type = object({
    calico_network_calico_cidr           = string
    network_service_cidr                 = optional(string)
    calico_node_address_autodetection_v4 = optional(string)
  })
}
%{ endif ~}