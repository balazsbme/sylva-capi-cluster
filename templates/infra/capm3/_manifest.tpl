{{- define "capm3-controlplane-infra-provider" -}}
cluster-kind: Metal3Cluster
x-cluster-resource: metal3-cluster-resource-hook
additional-resources: capm3-controlplane-additional-resources-hook
machinetemplate-kind: Metal3MachineTemplate
machinetemplate-resource: Metal3MachineTemplateResource-controlplane-hook
machinetemplate-name-prehook: Metal3MachineTemplateSpec-remove-url-hostname
{{- end -}}

{{- define "capm3-machinedeployment-infra-provider" -}}
additional-resources: capm3-machinedeployment-additional-resources
machinetemplate-kind: Metal3MachineTemplate
machinetemplate-resource: Metal3MachineTemplateResource-machinedeployment-hook
machinetemplate-name-prehook: Metal3MachineTemplateSpec-remove-url-hostname
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
configtemplate-resource: {{ printf "capm3-%s-configtemplate-resource-hook" .bootstrap_provider }}
{{- end }}
machinedeployment-resource: capm3-machinedeployment-resource
cluster-kind: Metal3Cluster
x-cluster-resource: metal3-cluster-resource-hook
{{- end -}}


{{- define "capm3-controlplane-additional-resources-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

  {{- include "Metal3DataTemplate-CP" . -}}

  {{- if ne $envAll.Values.agent_config_format "ignition" -}}
    {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
    {{- if $envAll.Values.capm3.provisioning_pool_name -}}
      {{- include "provisioning-ippool" $envAll }}
    {{- end }}
{{ include "primary-ippool" $envAll -}}
  {{- end -}}

{{- end -}}


{{- define "capm3-machinedeployment-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- tuple $envAll $machine_deployment_def.machinedeployment_name $machine_deployment_def.network_interfaces $machine_deployment_def.capm3.provisioning_pool_interface $machine_deployment_def.capm3.primary_pool_interface $machine_deployment_def.capm3 $machine_deployment_def.labels | include "Metal3DataTemplate-MD" -}}

{{- end -}}


{{- define "capm3-machinedeployment-resource" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}


{{- define "metal3-cluster-resource-hook" -}}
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
