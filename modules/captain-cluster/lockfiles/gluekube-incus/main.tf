# Stand-in for terraform/gluekube when cluster_metadata.cloud is "incus".
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-Incus.git?ref=v0.1.0"
}
