apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: rke2-calico
  namespace: kube-system
spec:
  valuesContent: |-
{{ .Values.cni.calico.helm_values | toYaml | indent 4 }}
