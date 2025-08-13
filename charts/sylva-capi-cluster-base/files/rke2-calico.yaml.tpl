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
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "calico") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 2 }}
{{- end -}}
