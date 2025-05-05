{{- define "MachinePool-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinepool_def := index . 1 -}}

spec:
  template:
    spec:
      bootstrap:
        dataSecretName: ""

{{- end }}
