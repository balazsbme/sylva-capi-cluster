{{- define "cabpk-controlplane-bootstrap-provider" -}}
controlplane-kind: KubeadmControlPlane
controlplane-resource: KubeadmControlPlaneResource-hook
{{- end -}}

{{- define "cabpk-machinedeployment-bootstrap-provider" -}}
machinedeployment-def: "cabpk-machinedeployment-def-hook"
configtemplate-kind: KubeadmConfigTemplate
configtemplate-resource: KubeadmConfigTemplateResource-hook
{{- end -}}

{{- define "cabpk-machinedeployment-def-hook" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{/*********** Set the default machine_deployments.X.kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($machine_deployment_def.kubeadm) }}
kubeadm: {}    {{/* FIXME  ------------------------------------------------------------------------ */}}
  {{ end }}

{{- end -}}
