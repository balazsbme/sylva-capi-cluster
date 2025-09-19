{{- define "cabpck-bootstrap-cp-provider" -}}
controlplane-kind: CK8sControlPlane
configtemplate-kind: CK8sConfigTemplate
config-kind: CK8sConfig
controlplane:
  controlplane-resource-overlay: CK8sControlPlane-resource-overlay
machinedeployment:
  configtemplate-resource-overlay: CK8sConfigTemplate-resource-overlay
machinepool:
  config-resource-overlay: CK8sConfig-resource-overlay
{{- end -}}
