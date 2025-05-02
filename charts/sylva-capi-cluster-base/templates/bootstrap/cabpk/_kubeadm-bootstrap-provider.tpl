{{- define "cabpk-bootstrap-cp-provider" -}}
controlplane-kind: KubeadmControlPlane
configtemplate-kind: KubeadmConfigTemplate
controlplane:
  controlplane-resource-overlay: KubeadmControlPlane-resource-overlay
  post-controlplane-resource: cabpk-post-controlplane-resource
machinedeployment:
  machinedeployment-def-overlay: cabpk-machinedeployment-def-overlay
  configtemplate-resource-overlay: KubeadmConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpk-post-configtemplate-resource
{{- end -}}


{{- define "cabpk-machinedeployment-def-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{/*********** Set the default machine_deployments.X.kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($machine_deployment_def.kubeadm) }}
kubeadm: {}    {{/* FIXME  ------------------------------------------------------------------------ */}}
  {{ end }}

{{- end -}}
