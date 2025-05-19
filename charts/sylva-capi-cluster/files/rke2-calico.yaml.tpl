apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: rke2-calico
  namespace: kube-system
spec:
  bootstrap: true
  chart: {{ .Values.helm_oci_url.calico | default "rke2-calico" }}
  repo: {{ empty .Values.helm_oci_url.calico | ternary "https://rke2-charts.rancher.io" "" }}
  version: {{ .Values.helm_versions.calico }}
  targetNamespace: kube-system
  {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico) }}
  repoCA: |- {{ empty .Values.helm_extra_ca_certs.calico | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico | nindent 10 }}
  {{- end }}
  valuesContent: |-
    {{ .Values.cni.calico.helm_values | toYaml | nindent 10 }}