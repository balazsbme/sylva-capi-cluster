apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: rke2-coredns
  namespace: kube-system
spec:
  bootstrap: true
  chart: {{ index .Values.helm_oci_url "coredns" | default "rke2-coredns" }}
  repo: {{ empty (index .Values.helm_oci_url "coredns") | ternary "https://rke2-charts.rancher.io" "" }}
  version: {{ index .Values.helm_versions "coredns" }}
  targetNamespace: kube-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "coredns") | trim -}}
{{- if $repoCA }}
  {{ $repoCA | nindent 2 }}
{{- end }}
  valuesContent: |- {{ .Values.coredns.helm_values | toYaml | nindent 6 }}
