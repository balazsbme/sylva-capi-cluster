{{- define "cabpr-bootstrap-cp-provider" -}}
controlplane-kind: RKE2ControlPlane
configtemplate-kind: RKE2ConfigTemplate
controlplane:
  additional-resources: cabpr-controlplane-additional-resources
  controlplane-resource-overlay: RKE2ControlPlane-resource-overlay
  post-controlplane-resource: cabpr-post-controlplane-resource
machinedeployment:
  configtemplate-resource-overlay: RKE2ConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpr-post-configtemplate-resource
{{- end -}}

{{- define "cabpr-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}

  {{- if (tuple $envAll "cluster-resource" | include "in-resource-groups") }}
    {{- if ne $envAll.Values.capi_providers.infra_provider "capd" -}}
      {{- include "rke2-cp-files-secret" $envAll }}
    {{- end -}}
  {{- end -}}

{{- end -}}
