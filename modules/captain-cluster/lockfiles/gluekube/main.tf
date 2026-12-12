# Stand-in for a captain's terraform/gluekube. A captain uses one of these modules, so the lock covers all three.
module "hetznercloud" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-HetznerCloud.git?ref=v1.8.1"
}

module "aws" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-AWS.git?ref=v0.7.0"
}

module "proxmox" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-Proxmox.git?ref=v0.11.0"
}
