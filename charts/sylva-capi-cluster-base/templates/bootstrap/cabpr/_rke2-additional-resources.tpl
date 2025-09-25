{{- define "rke2-cp-files-secret" -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: rke2-cp-files
stringData:
  metallb-resources: |-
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
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "metallb-resources") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 6 }}
{{- end }}
      valuesContent: |-
        {{ mergeOverwrite (dict "cluster_virtual_ip" .Values.cluster_virtual_ip) (deepCopy .Values.metallb) | toYaml | nindent 10 }}
{{- end -}}

