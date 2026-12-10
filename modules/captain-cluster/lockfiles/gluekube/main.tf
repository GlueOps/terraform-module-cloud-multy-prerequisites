# Stand-in for a captain's terraform/gluekube. A captain uses one of these modules, so the lock covers all three.
module "hetznercloud" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-HetznerCloud.git?ref=0570e65ad39e394ef5cc3279fca2f14ca0e76743"
}

module "aws" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-AWS.git?ref=dd684d7a2e6bf3d17780cdae5126b1aa935210c8"
}

module "proxmox" {
  source = "git::https://github.com/GlueOps/opentofu-module-GlueKube-Proxmox.git?ref=292bbe952b3b66a66a465b82c1cb742cbf456c9a"
}
