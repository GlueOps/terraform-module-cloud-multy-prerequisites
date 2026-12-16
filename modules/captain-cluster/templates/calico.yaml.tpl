installation:
  enabled: true
  kubernetesProvider: EKS
  typhaMetricsPort: 9093
  cni:
    type: Calico
  calicoNetwork:
    bgp: Disabled
    ipPools:
    - cidr: ${calico_network_calico_cidr}
      encapsulation: VXLAN

apiServer:
  enabled: true

# Resource requests and limits for the tigera/operator pod.
resources: {}

# Tolerations for the tigera/operator pod.
tolerations:
- effect: NoExecute
  operator: Exists
- effect: NoSchedule
  operator: Exists
- key: "glueops.dev/role"
  operator: "Equal"
  value: "glueops-platform"
  effect: "NoSchedule"

# NodeSelector for the tigera/operator pod.
nodeSelector:
  kubernetes.io/os: linux

# Custom annotations for the tigera/operator pod.
podAnnotations: {}

# Custom labels for the tigera/operator pod.
podLabels: {}

# Image and registry configuration for the tigera/operator pod.
tigeraOperator:
  image: tigera/operator
  version: ${tigera_operator_version}
  registry: quay.repo.gpkg.io
calicoctl:
  image: dockerhub.repo.gpkg.io/calico/ctl
  tag: ${calico_ctl_version}
