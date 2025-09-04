---
apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: metallb-resources
  namespace: metallb-system
spec:
  bootstrap: true
  chart: {{ index .Values.helm_oci_url "metallb-resources" | default "metallb-resources" }}
  repo: {{ empty (index .Values.helm_oci_url "metallb-resources") | ternary "https://gitlab.com/api/v4/projects/62761003/packages/helm/base" "" }}
  version: {{ index .Values.helm_versions "metallb-resources" }}
  targetNamespace: metallb-system
  {{- if (or .Values.helm_extra_ca_certs.default (index .Values.helm_extra_ca_certs "metallb-resources")) }}
  repoCA: |- {{ empty (index .Values.helm_extra_ca_certs "metallb-resources") | ternary .Values.helm_extra_ca_certs.default (index .Values.helm_extra_ca_certs "metallb-resources") | nindent 10 }}
  {{- end }}
  valuesContent: |-
    {{ mergeOverwrite (dict "cluster_virtual_ip" .Values.cluster_virtual_ip) (deepCopy .Values.metallb) | toYaml | nindent 4 }}
