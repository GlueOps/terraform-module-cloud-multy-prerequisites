# Stand-in for terraform/gluekube when cluster_metadata.cloud is "hetzner".
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-HetznerCloud.git?ref=v1.8.1"
}
