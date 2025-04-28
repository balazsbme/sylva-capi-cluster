{{- define "cabpr-bootstrap-cp-provider" -}}
controlplane-kind: RKE2ControlPlane
configtemplate-kind: RKE2ConfigTemplate
controlplane:
  controlplane-resource-overlay: RKE2ControlPlane-resource-overlay
  post-controlplane-resource: cabpr-post-controlplane-resource
machinedeployment:
  configtemplate-resource-overlay: RKE2ConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpr-post-configtemplate-resource
{{- end -}}
