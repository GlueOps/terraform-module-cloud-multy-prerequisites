# Records the module and provider versions the whole tenant configuration resolved to, in its state.
module "version_manifest" {
  source = "git::https://github.com/GlueOps/opentofu-module-version-manifest.git?ref=v0.1.0"
}
