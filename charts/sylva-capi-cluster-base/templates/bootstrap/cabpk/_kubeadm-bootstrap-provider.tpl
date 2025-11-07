{{- define "cabpk-bootstrap-cp-provider" -}}
controlplane-kind: KubeadmControlPlane
config-kind: KubeadmConfig
configtemplate-kind: KubeadmConfigTemplate
controlplane:
  additional-resources: cabpk-controlplane-additional-resources
  controlplane-resource-overlay: KubeadmControlPlane-resource-overlay
  post-controlplane-resource: cabpk-post-controlplane-resource
machinedeployment:
  machinedeployment-def-overlay: cabpk-machinedeployment-def-overlay
  configtemplate-resource-overlay: KubeadmConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpk-post-configtemplate-resource
machinepool:
  config-resource-overlay: KubeadmConfig-resource-overlay
{{- end -}}


{{- define "cabpk-machinedeployment-def-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{/*********** Set the default machine_deployments.X.kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($machine_deployment_def.kubeadm) }}
kubeadm: {}    {{/* FIXME  ------------------------------------------------------------------------ */}}
  {{ end }}

{{- end -}}

{{- define "cabpk-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if tuple $envAll "cluster-resource" | include "in-resource-groups" -}}
    {{- include "create-ca-secret-for-node" (tuple $envAll) }}
  {{- end -}}
{{- end -}}
