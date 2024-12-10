{{- define "cabpr-controlplane-bootstrap-provider" -}}
controlplane-kind: RKE2ControlPlane
controlplane-resource: RKE2ControlPlaneResource-hook
{{- end -}}

{{- define "cabpr-machinedeployment-bootstrap-provider" -}}
configtemplate-kind: RKE2ConfigTemplate
configtemplate-resource: RKE2ConfigTemplateResource-hook
{{- end -}}
