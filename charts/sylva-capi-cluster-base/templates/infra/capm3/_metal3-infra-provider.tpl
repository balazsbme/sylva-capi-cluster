{{- define "capm3-infra-provider" -}}
cluster-kind: Metal3Cluster
machinetemplate-kind: Metal3MachineTemplate
controlplane:
  controlplane-def-overlay: capm3-controlplane-def-overlay
  x-cluster-resource-overlay: metal3-cluster-resource-overlay
  additional-resources: capm3-controlplane-additional-resources
  machinetemplate-resource-overlay: Metal3MachineTemplate-resource-CP-overlay
  machinetemplate-name-spec-preprocess: Metal3MachineTemplateSpec-remove-url-hostname
  controlplane-resource-overlay: {{ printf "capm3-%s-controlplane-resource-overlay" .bootstrap_provider }}
machinedeployment:
  machinedeployment-def-overlay: capm3-machinedeployment-def-overlay
  additional-resources: capm3-machinedeployment-additional-resources
  machinetemplate-resource-overlay: Metal3MachineTemplate-resource-MD-overlay
  machinetemplate-name-spec-preprocess: Metal3MachineTemplateSpec-remove-url-hostname
  configtemplate-resource-overlay: {{ printf "capm3-%s-configtemplate-resource-overlay" .bootstrap_provider }}
  machinedeployment-resource-overlay: capm3-machinedeployment-resource-overlay
{{- end -}}


{{- define "capm3-controlplane-def-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

(default)capm3: {{ $envAll.Values.capm3 | toYaml | nindent 2 }}
{{ include "capm3-sylva-longhorn-disks" . }}

{{- end -}}


{{- define "capm3-machinedeployment-def-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

(default)capm3: {{ $envAll.Values.capm3 | toYaml | nindent 2 }}
{{ include "capm3-sylva-longhorn-disks" . }}

{{- end -}}


{{- define "capm3-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if (tuple $envAll "base" | include "in-resource-groups") }}
    {{- include "Metal3DataTemplate-CP" . -}}

    {{- if ne $envAll.Values.agent_config_format "ignition" -}}
      {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
      {{- $networks := mergeOverwrite (deepCopy $envAll.Values.capm3.networks) (deepCopy ($envAll.Values.control_plane.capm3.networks | default dict)) }}
      {{- tuple $envAll $networks | include "validate-networks" }}
      {{- range $network_name, $network_def := $networks }}
        {{- include "ippool" (tuple $envAll $network_name $network_def) -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}

  {{- if (tuple $envAll "baremetal-hosts" | include "in-resource-groups") -}}
    {{- include "baremetal-hosts" (tuple $envAll $controlplane_def) -}}
  {{- end -}}

{{- end -}}


{{- define "capm3-machinedeployment-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

  {{- tuple $envAll $machinedeployment_def.machinedeployment_name $machinedeployment_def.network_interfaces $machinedeployment_def.capm3 $machinedeployment_def.labels | include "Metal3DataTemplate-MD" -}}

{{- end -}}


{{- define "capm3-machinedeployment-resource-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machinedeployment_def := index . 1 -}}

# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}


{{- define "metal3-cluster-resource-overlay" -}}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if $envAll.Values.capm3.label_sync_prefixes }}
metadata:
  annotations:
    metal3.io/metal3-label-sync-prefixes: {{ $envAll.Values.capm3.label_sync_prefixes }}
  {{- end }}
spec:
  controlPlaneEndpoint:
    host: {{ $envAll.Values.cluster_virtual_ip }}
    port: 6443
  noCloudProvider: true
{{- end -}}
