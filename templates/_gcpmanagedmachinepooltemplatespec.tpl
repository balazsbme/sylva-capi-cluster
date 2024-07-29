{{- define "GCPManagedMachinePoolTemplateSpec" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_pool_def := index . 1 -}}
  {{- $aggregated_capg := deepCopy ($machine_pool_def | default dict)  -}}
{{ $aggregated_capg.capg | toYaml -}}
{{- end }}
