locals {
  # The generated vault main.tf uses the module source its committed lock file was built from.
  vault_configuration_source = regex("source = \"([^\"]+)\"", file("${path.module}/lockfiles/vault-configuration/main.tf"))[0]

  # Written into each captain terraform folder so its state records the versions it applied.
  version_manifest_tf = file("${path.module}/templates/version_manifest.tf")
}

module "captain_repository" {
  for_each        = local.environment_map
  source          = "../github-captain-repository/0.1.0"
  repository_name = "${each.value.environment_name}.${var.tenant.parent_zone_name}"

}



module "captain_repository_files" {
  for_each        = local.environment_map
  source          = "../github-captain-repository-files/0.1.0"
  repository_name = module.captain_repository[each.key].repository_name
  files_to_create = merge(each.value.cluster_metadata.cloud != "eks" ? {} : {
    "calico.yaml" = templatefile("${path.module}/templates/calico.yaml.tpl", {
      calico_network_calico_cidr = each.value.cluster_metadata.calico_network_calico_cidr
      tigera_operator_version    = local.tigera_operator_version
      calico_ctl_version         = local.calico_ctl_version
    })
    }, !each.value.kubeadm_cluster ? {} : {
    # file(), not templatefile(): the workflow is full of ${{ }}.
    ".github/workflows/captain-upgrade.yml" = file("${path.module}/templates/captain-upgrade.yml")
    # Only the providers of the cluster's own GlueKube module, so tofu init has nothing to prune.
    "terraform/gluekube/.terraform.lock.hcl" = file("${path.module}/lockfiles/gluekube-${each.value.cluster_metadata.cloud}/terraform.lock.hcl")
    }, each.value.cluster_metadata.cloud != "eks" ? {} : {
    "terraform/kubernetes/.terraform.lock.hcl" = file("${path.module}/lockfiles/kubernetes/terraform.lock.hcl")
    }, {
    "argocd.yaml"                                       = module.argocd_helm_values[each.value.environment_name].helm_values
    "platform.yaml"                                     = module.glueops_platform_helm_values[each.value.environment_name].helm_values
    "README.md"                                         = module.tenant_readmes[each.value.environment_name].tenant_readme
    "terraform/vault/configuration/.terraform.lock.hcl" = file("${path.module}/lockfiles/vault-configuration/terraform.lock.hcl")
    "terraform/kubernetes/version_manifest.tf"          = local.version_manifest_tf
    "terraform/vault/configuration/version_manifest.tf" = local.version_manifest_tf
    "terraform/gluekube/version_manifest.tf"            = local.version_manifest_tf
    "terraform/gluekube/.tfvars"                        = try(module.generate_gluekube_creds[each.value.environment_name].gluekube_tfvars, "")
    "terraform/gluekube/variables.tf"                   = try(module.generate_gluekube_creds[each.value.environment_name].gluekube_variables_tf, "")
    "VERSIONS/aws.yaml"                                 = module.tenant_cluster_versions[each.value.environment_name].tenant_cluster_versions
    "VERSIONS/glueops.yaml"                             = module.glueops_platform_versions[each.value.environment_name].platform_versions
    ".gitignore"                                        = <<EOT

.terraform
*.log

EOT

    "terraform/vault/configuration/main.tf" = <<EOT
module "configure_vault_cluster" {
    source = "${local.vault_configuration_source}"
    oidc_client_secret = "${random_password.dex_vault_client_secret[each.key].result}"
    captain_domain = "${each.value.environment_name}.${var.tenant.parent_zone_name}"
    org_team_policy_mappings = [
      ${join(",\n    ", [for mapping in each.value.vault_github_org_team_policy_mappings : "{ oidc_groups = ${jsonencode(mapping.oidc_groups)}, policy_name = \"${mapping.policy_name}\" }"])}
    ]

    aws_region     = "${var.tenant.primary_region}"
    aws_s3_bucket_name  = "${var.tenant.s3_multi_region_access_point_arn}"
    aws_s3_key_vault_secret_file     = "${aws_route53_zone.clusters[each.key].name}/${local.vault_access_tokens_s3_key}"
    aws_access_key = "${aws_iam_access_key.vault_init_s3_v2[each.value.environment_name].id}"
    aws_secret_key =   "${aws_iam_access_key.vault_init_s3_v2[each.value.environment_name].secret}"
}

EOT

    "manifests/README.md" = <<EOT
# Tenant Customizations go here

## Examples
- ArgoCD App Projects
- Tenant Application Repo Stacks
- RBAC

EOT
  })
}
