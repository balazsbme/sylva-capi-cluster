{{- define "cabpr-controlplane-bootstrap-provider" -}}
controlplane-kind: RKE2ControlPlane
controlplane-resource: base-RKE2ControlPlaneSpec
post-controlplane-resource: cabpr-post-controlplane-resource-hook
{{- end -}}

{{- define "cabpr-machinedeployment-bootstrap-provider" -}}
configtemplate-kind: RKE2ConfigTemplate
configtemplate-resource: base-RKE2ConfigTemplateSpec
post-configtemplate-resource: cabpr-post-configtemplate-resource-hook
{{- end -}}
