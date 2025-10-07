apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: rke2-cilium
  namespace: kube-system
spec:
  bootstrap: true
  chart: {{ .Values.helm_oci_url.cilium | default "rke2-cilium" }}
  repo: {{ empty .Values.helm_oci_url.cilium | ternary "https://rke2-charts.rancher.io" "" }}
  version: {{ .Values.helm_versions.cilium }}
  targetNamespace: kube-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "cilium") | trim }}
{{- if $repoCA }}
      {{ $repoCA | nindent 2 }}
{{- end }}
