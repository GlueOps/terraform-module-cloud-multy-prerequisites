# Stand-in for terraform/gluekube in a captain whose cluster_metadata.cloud is "aws", so its lock has only that module's providers.
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-AWS.git?ref=v0.7.0"
}
