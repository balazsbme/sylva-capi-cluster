{{- define "cabpr-controlplane-bootstrap-provider" -}}
control-plane-kind: RKE2ControlPlane
control-plane-spec: RKE2ControlPlaneSpec
{{- end -}}

{{- define "cabpr-machinedeployment-bootstrap-provider" -}}
config-template-kind: RKE2ConfigTemplate
config-template-spec: RKE2ConfigTemplateSpec
{{- end -}}
