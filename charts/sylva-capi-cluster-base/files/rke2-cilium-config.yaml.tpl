apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: rke2-cilium
  namespace: kube-system
spec:
  valuesContent: |-
    {{ .Values.cni.cilium.helm_values | toYaml | nindent 8 }}
