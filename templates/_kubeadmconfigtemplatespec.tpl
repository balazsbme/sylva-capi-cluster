{{- define "KubeadmConfigTemplateSpec" -}}

  {{/*********** Initialize the components of the KubeadmConfigTemplate.spec.template.spec fields */}}
  {{- $base := include "base-KubeadmConfigTemplateSpec" . | fromYaml }}
  {{- $infra := include (printf "%s-KubeadmConfigTemplateSpec" .Values.capi_providers.infra_provider) . | fromYaml }}

joinConfiguration: {{ mergeOverwrite $base.joinConfiguration $infra.joinConfiguration | toYaml | nindent 2 }}
{{- if .Values.ntp }}
ntp: {{ mergeOverwrite $base.ntp $infra.ntp | toYaml | nindent 2 }}
{{- end }}
preKubeadmCommands:
  {{ $infra.preKubeadmCommands | toYaml | nindent 2 }}
  {{ $base.preKubeadmCommands | toYaml | nindent 2 }}
files: {{ concat $base.files $infra.files | toYaml | nindent 2 }}
users: {{ concat $base.users $infra.users | toYaml | nindent 2 }}
{{- end }}
