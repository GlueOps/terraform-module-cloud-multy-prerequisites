# Stand-in for terraform/gluekube when cluster_metadata.cloud is "proxmox".
module "gluekube" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-Proxmox.git?ref=v0.11.1"
}
