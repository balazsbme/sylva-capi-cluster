{{- define "Cluster-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinepool_def := index . 1 -}}

spec:
  (delete)clusterNetwork: nil
{{- end }}
