{{- define "capm3-controlplane-infra-provider" -}}
control-plane-def: "capm3-control-plane-def-overwrite"
machine-template-kind: Metal3MachineTemplate
machine-template-spec: Metal3MachineTemplateSpec-CP
machine-template-name-overwrite: Metal3MachineTemplateSpec-remove-url-hostname
cluster-kind: Metal3Cluster
cluster-spec: metal3-cluster-overwrite
{{- end -}}

{{- define "capm3-machinedeployment-infra-provider" -}}
machine-deployment-def: "capm3-machine-deployment-def-overwrite" #TODO : sortir machine_deployment_spec dans un template à part
machine-template-kind: Metal3MachineTemplate
machine-template-spec: Metal3MachineTemplateSpec-MD
machine-template-name-overwrite: Metal3MachineTemplateSpec-remove-url-hostname
cluster-kind: Metal3Cluster
cluster-spec: metal3-cluster-overwrite
{{- end -}}


{{- define "capm3-control-plane-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $labels := index . 3 -}}

  {{- $additional_resources := list -}}

  {{ $additional_resources := append $additional_resources (include "Metal3DataTemplate-CP" $envAll) }}

  {{- if ne .Values.agent_config_format "ignition" }}
    {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
    {{- if .Values.capm3.provisioning_pool_name }}
      {{ $additional_resources := append $additional_resources (include "provisioning-ippool" $envAll) }}
    {{- end -}}
    {{ $additional_resources := append $additional_resources (include "primary-ippool" $envAll) }}
  {{- end -}}

  {{- dict "control-plane-def" $control_plane_def
         "additional-resources" $additional_resources
    | toJson -}}
{{- end -}}


{{- define "capm3-machine-deployment-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
  {{- $labels := index . 3 -}}

  {{- $additional_resources := list -}}

  {{ $additional_resources := append $additional_resources (tuple $envAll $machine_deployment_name $machine_deployment_def.network_interfaces $machine_deployment_def.capm3.provisioning_pool_interface $machine_deployment_def.capm3.primary_pool_interface $machine_deployment_def.capm3 $labels | include "Metal3DataTemplate-MD") }}

  {{- $_ := mergeOverwrite $machine_deployment_def.machine_deployment_spec (include "metal3-machine-deployment-spec" . | fromYaml) -}}

  {{- dict "machine-deployment-def" $machine_deployment_def
         "additional-resources" $additional_resources
    | toJson -}}
{{- end -}}

{{- define "metal3-machine-deployment-spec" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}


{{- define "metal3-cluster" -}}
metadata:
  {{- if .Values.capm3.label_sync_prefixes }}
  annotations:
    metal3.io/metal3-label-sync-prefixes: {{ .Values.capm3.label_sync_prefixes }}
  {{- end }}
spec:
  controlPlaneEndpoint:
    host: {{ .Values.cluster_virtual_ip }}
    port: 6443
  noCloudProvider: true
{{- end -}}

{{- define "metal3-cluster-overwrite" -}}
  {{- $envAll := index . 0 -}}
  {{- $x_cluster_resource := index . 1 -}}

  {{- $x_cluster_resource := mergeOverwrite $x_cluster_resource (include "metal3-cluster" $envAll | fromYaml) -}}

  {{- $x_cluster_resource | toJson -}}
{{- end -}}
