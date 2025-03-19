{{- define "cabpr-bootstrap-provider" -}}
controlplane-kind: RKE2ControlPlane
configtemplate-kind: RKE2ConfigTemplate
controlplane:
  controlplane-resource-overlay: RKE2ControlPlane-resource-overlay
  post-controlplane-resource: cabpr-post-controlplane-resource
  additional-resources: cabpr-controlplane-additional-resources
machinedeployment:
  configtemplate-resource-overlay: RKE2ConfigTemplate-resource-overlay
  post-configtemplate-resource: cabpr-post-configtemplate-resource
{{- end -}}

{{- define "cabpr-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if and (tuple $envAll "cluster-resource" | include "in-resource-groups")
           $envAll.Values.unset_cabpr_upgrade_cluster_paused -}}

    {{- include "post-upgrade-hook" $envAll -}}
  {{- end -}}
{{- end -}}
