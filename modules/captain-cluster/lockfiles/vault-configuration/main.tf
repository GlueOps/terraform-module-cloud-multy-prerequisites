# Stand-in for a captain's terraform/vault/configuration. captain-repo.tf writes this same source into captains.
module "configure_vault_cluster" {
  source = "git::https://github.com/GlueOps/terraform-module-kubernetes-hashicorp-vault-configuration.git?ref=v0.15.3"
}
