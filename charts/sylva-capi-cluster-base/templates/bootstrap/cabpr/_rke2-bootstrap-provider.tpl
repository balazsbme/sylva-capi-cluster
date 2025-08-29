{{- define "cabpr-bootstrap-cp-provider" -}}
controlplane-kind: RKE2ControlPlane
config-kind: RKE2Config
configtemplate-kind: RKE2ConfigTemplate
controlplane:
  additional-resources: cabpr-controlplane-additional-resources
  controlplane-resource-overlay: RKE2ControlPlane-resource-overlay
  post-controlplane-resource: cabpr-post-controlplane-resource
machinedeployment:
  configtemplate-resource-overlay: RKE2ConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpr-post-configtemplate-resource
machinepool:
  config-resource-overlay: RKE2Config-resource-overlay
{{- end -}}

{{- define "cabpr-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if (tuple $envAll "cluster-resource" | include "in-resource-groups") }}
    {{- include "create-ca-secret-for-node" (tuple $envAll) }}
    {{- if $envAll.Values.control_plane.rke2 | dig "backupConfig" "s3" false }}
      {{- include "rke2-backup-s3-credential-secret" (tuple (printf "%s-rke2-backup-s3-config" $envAll.Values.name) $envAll.Values.control_plane.rke2.backupConfig.s3) }}
    {{- end }}
    {{- if ne $envAll.Values.capi_providers.infra_provider "capd" -}}
      {{- include "rke2-cp-files-secret" $envAll }}
    {{- end -}}
  {{- end -}}

{{- end -}}
