{{ define "ONEMachineTemplateSpec-MD" }}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_name := index . 1 -}}
{{- $machine_capone_specs := index . 2 -}}
templateName: {{ $envAll.Values.capone.worker_template }}
{{ end }}
