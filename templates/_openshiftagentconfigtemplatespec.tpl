{{- define "OpenShiftAgentBootstrapConfigTemplateSpec" -}}
{{- $envAll := index . 0 -}}

{{- /* Pick the last machine deployment group that has non zero replica */}}
{{- $worker_machine_group := "" }}
{{- range $md_name, $md_values := $envAll.Values.machine_deployments }}
  {{- if or (eq $worker_machine_group "") (dig "replicas" 0 $md_values) }}
    {{- $worker_machine_group = $md_name }}
  {{- end }}
{{- end }}

{{- if and (tuple $envAll | include "useNMStateConfig" | eq "true") (ne $worker_machine_group "") }}
nmStateConfigLabelSelector:
  matchLabels:
    sylva.org/nmstate: {{ printf "%s-%s" $envAll.Values.name $worker_machine_group }}
{{- end }}
{{- /* agentbootstrapconfigtemplate has a additionalNTPSources, so set second arg to true */}}
{{ tuple $envAll true | include "openshiftCommonBootstrapSpec" }}
{{- end }}
