# Stand-in for a captain's terraform/kubernetes, so the committed lock covers every provider the EKS module needs.
module "captain" {
  source = "git::https://github.com/GlueOps/terraform-module-cloud-aws-kubernetes-cluster.git?ref=v0.56.0"
}
