{{- define "AgentBootstrapConfigTemplateSpec" -}}
{{- $envAll := index . 0 -}}

{{- /* Pick the last machine deployment group that has non zero replica */}}
{{- $worker_machine_group := "" }}
{{- range $md_name, $md_values := $envAll.Values.machine_deployments }}
  {{- if (dig "replicas" 0 $md_values) }}
    {{- $worker_machine_group = $md_name }}
  {{- end }}
{{- end }}

{{- if eq $worker_machine_group "" }}
  {{ printf "[ERROR] None of the machine deployment group has non-zero replicas" | fail }}
{{- end -}}

nmStateConfigLabelSelector:
  matchLabels:
    sylva.org/nmstate: {{ printf "%s-%s" $envAll.Values.name $worker_machine_group }}
{{ tuple $envAll | include "openshiftCommonBootstrapSpec" }}
{{- end }}
