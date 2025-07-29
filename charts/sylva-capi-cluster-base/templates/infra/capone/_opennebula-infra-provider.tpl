{{- define "capone-infra-provider" -}}
cluster-kind: ONECluster
machinetemplate-kind: ONEMachineTemplate
controlplane:
  x-cluster-resource-overlay: ONECluster-resource-overlay
  additional-resources: capone-controlplane-additional-resources
  machinetemplate-resource-overlay: ONEMachineTemplate-resource-CP-overlay
  controlplane-resource-overlay: {{ printf "capone-%s-controlplane-resource-overlay" .bootstrap_provider }}
machinedeployment:
  machinedeployment-resource-overlay: capone-machinedeployment-resource-overlay
  machinetemplate-resource-overlay: ONEMachineTemplate-resource-MD-overlay
  configtemplate-resource-overlay: {{ printf "capone-%s-configtemplate-resource-overlay" .bootstrap_provider }}
{{- end -}}


{{- define "capone-machinedeployment-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

{{- end -}}


{{- define "ONECluster-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  controlPlaneEndpoint:
    host: {{ $envAll.Values.cluster_virtual_ip }}
    port: 6443
  secretName: {{ $envAll.Values.name }}
  publicNetwork:
    name: {{ $envAll.Values.capone.public_network }}
  images: {{ $envAll.Values.capone.images | toYaml | nindent 4 }}
  templates: {{ $envAll.Values.capone.templates | toYaml | nindent 4 }}
{{- end -}}


{{- define "capone-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if (tuple $envAll "base" | include "in-resource-groups") -}}
{{ include "capone-secret" $envAll }}
    {{- if eq $envAll.Values.capi_providers.bootstrap_provider "cabpk" }}
{{ include "capone-cloud-provider-manifest-crs" $envAll }}
    {{ end }}
  {{ end }}

{{- end -}}
