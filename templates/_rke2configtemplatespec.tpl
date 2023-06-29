{{- define "RKE2ConfigTemplateSpec" }}

  {{/*********** Initialize the components of the RKE2ConfigTemplateSpec.spec.template.spec fields */}}
  {{- $base := include "base-RKE2ConfigTemplateSpec" . | fromYaml }}
  {{- $infra := include (printf "%s-RKE2ConfigTemplateSpec" .Values.capi_providers.infra_provider) . | fromYaml }}

agentConfig: {{ mergeOverwrite $infra.agentConfig $base.agentConfig (dict "kubelet" (dict "extraArgs" (concat $base.agentConfig.kubelet.extraArgs $infra.agentConfig.kubelet.extraArgs))) | toYaml | nindent 2 }}
preRKE2Commands:
  {{ $infra.preRKE2Commands | toYaml | nindent 2 }}
  {{ $base.preRKE2Commands | toYaml | nindent 2 }}
files: {{ concat $base.files $infra.files | toYaml | nindent 2 }}
{{- end }}
