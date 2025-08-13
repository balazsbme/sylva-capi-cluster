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
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "calico") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 2 }}
{{- end -}}
