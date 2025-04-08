{{- define "cabpck-bootstrap-cp-provider" -}}
controlplane-kind: CK8sControlPlane
configtemplate-kind: CK8sConfigTemplate
controlplane:
  controlplane-resource-overlay: CK8sControlPlane-resource-overlay
machinedeployment:
  machinedeployment-def-overlay: cabpck-machinedeployment-def-overlay
  configtemplate-resource-overlay: CK8sConfigTemplate-resource-overlay
{{- end -}}


{{- define "cabpck-machinedeployment-def-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}
{{- end -}}
