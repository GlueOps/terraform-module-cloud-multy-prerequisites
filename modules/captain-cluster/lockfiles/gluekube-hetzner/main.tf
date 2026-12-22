# Stand-in for terraform/gluekube in a captain whose cluster_metadata.cloud is "hetzner", so its lock has only that module's providers.
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-HetznerCloud.git?ref=v1.8.1"
}
