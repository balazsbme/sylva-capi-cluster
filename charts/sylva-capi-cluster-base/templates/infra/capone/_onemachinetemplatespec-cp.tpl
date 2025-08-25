{{ define "ONEMachineTemplate-resource-CP-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  template:
    spec:
      templateName: {{ $envAll.Values.capone.master_template }}
{{ end }}
