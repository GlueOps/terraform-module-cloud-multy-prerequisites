# GlueOps platform component version pins (NOT terraform/provider requirements —
# those live in providers.tf). These are the values a cluster upgrades to when
# its ?ref= pin moves to the release carrying this file.
locals {
  argocd_app_version        = "v3.4.13"
  codespace_version         = "v0.173.0" # captain upgrades run <version>-slim
  argocd_helm_chart_version = "10.2.2"
  glueops_platform_version  = "feat/otel-20260902" # keep in sync with the ?ref= of module.glueops_platform_helm_values in generate-helm-values.tf. TODO(before merge): the release cut from platform-helm-chart-platform#1486
  platform_crds_version     = "v0.1.8"             # pin of GlueOps/platform-crds (the layer-0 CRD bundle), applied by captain_utils `crds` before argocd and before the platform chart.
  # TODO(before merge): platform_crds_version must be the release cut from platform-crds#93 (kube-prometheus-stack +
  # opentelemetry-operator CRDs) — the monitoring stack in the platform chart above cannot start without them.
  # >= v0.1.3 ships CRDs for conditionally-deployed components in profile subcharts, selected from the cluster's
  # platform.yaml — it needs a codespace_version whose captain_utils renders with `helm template --include-crds`.
  calico_helm_chart_version = "v3.31.4"
  calico_ctl_version        = "v3.31.4"
  tigera_operator_version   = "v1.40.7"
  terraform_module_version  = "v0.57.0"
  gatekeeper_tag            = "v0.1.1@sha256:33f96e0ecc628078c00c68722a670fb72693860219219972503df0ee2c6a3ece"
  otel_extension_version    = "v0.4.0" # the GlueOps links panel in Argo CD
}
