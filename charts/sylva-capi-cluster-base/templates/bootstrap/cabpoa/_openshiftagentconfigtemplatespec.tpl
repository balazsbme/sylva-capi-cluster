{{- define "OpenshiftAssistedConfig-resource-overlay" -}}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_def := index . 1 -}}

spec:
  nmStateConfigLabelSelector:
    matchLabels:
      sylva.org/nmstate: {{ printf "%s-%s" $envAll.Values.name $machine_deployment_def.machinedeployment_name }}
{{- /* OpenshiftAssistedConfigTemplate has a additionalNTPSources, so set second arg to true */}}
{{ tuple $envAll true | include "openshiftCommonBootstrapSpec" | nindent 2 }}
{{- end }}

{{- define "OpenshiftAssistedConfigTemplate-resource-overlay" }}
spec:
  template: {{ include "OpenshiftAssistedConfig-resource-overlay" . | nindent 4 }}
{{- end }}
