{{- define "GCPMachineTemplateSpec-MD" -}}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_name := index . 1 -}}
{{- $machine_deployment_def := index . 2 -}}
{{- $aggregated_capg := mergeOverwrite (deepCopy ($envAll.Values.capg | default dict)) (deepCopy ($machine_deployment_def.capg | default dict))  -}}
{{- $aggregated_capg.machineSpec | toYaml -}}

{{ end }}
