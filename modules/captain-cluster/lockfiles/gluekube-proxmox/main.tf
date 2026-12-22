# Stand-in for terraform/gluekube in a captain whose cluster_metadata.cloud is "proxmox", so its lock has only that module's providers.
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-Proxmox.git?ref=v0.8.0"
}
