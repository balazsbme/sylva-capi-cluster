apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: rke2-calico-crd
  namespace: kube-system
spec:
  bootstrap: true
  chart: {{ index .Values.helm_oci_url "calico-crd" | default "rke2-calico-crd" }}
  repo: {{ empty (index .Values.helm_oci_url "calico-crd") | ternary "https://rke2-charts.rancher.io" "" }}
  version: {{ index .Values.helm_versions "calico-crd" }}
  targetNamespace: kube-system
  {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico) }}
  repoCA: |- {{ empty .Values.helm_extra_ca_certs.calico | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico | nindent 10 }}
  {{- end }}