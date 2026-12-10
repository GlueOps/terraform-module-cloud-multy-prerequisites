# Stand-in for a captain's terraform/vault/configuration. captain-repo.tf writes this same source into captains.
module "configure_vault_cluster" {
  source = "git::https://github.com/GlueOps/terraform-module-kubernetes-hashicorp-vault-configuration.git?ref=884803cc4555a11af5d4f9a1d2522a01f930a8a2"
}
