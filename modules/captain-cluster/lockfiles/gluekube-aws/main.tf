# Stand-in for terraform/gluekube when cluster_metadata.cloud is "aws".
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-AWS.git?ref=v0.8.0"
}
