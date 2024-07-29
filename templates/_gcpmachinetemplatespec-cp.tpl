{{ define "GCPMachineTemplateSpec-CP" }}
{{- $aggregated_capg := mergeOverwrite (deepCopy (.Values.capg | default dict)) (deepCopy (.Values.control_plane.capg | default dict)) -}}
{{ $aggregated_capg.machineSpec | toYaml }}
{{ end }}
