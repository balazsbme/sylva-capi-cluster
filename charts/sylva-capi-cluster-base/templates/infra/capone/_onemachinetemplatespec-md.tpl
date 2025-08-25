{{ define "ONEMachineTemplate-resource-MD-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

spec:
  template:
    spec:
      templateName: {{ $envAll.Values.capone.worker_template }}
{{ end }}
