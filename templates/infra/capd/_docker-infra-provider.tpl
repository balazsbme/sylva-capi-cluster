{{- define "capd-infra-provider" -}}
cluster-kind: DockerCluster
machinetemplate-kind: DockerMachineTemplate
controlplane:
  controlplane-def-overlay: capd-controlplane-def-overlay
  machinetemplate-resource-overlay: DockerMachineTemplate-resource-CP-overlay
  x-cluster-resource-overlay: DockerCluster-resource-overlay
  controlplane-resource-overlay: {{ printf "capd-%s-controlplane-resource-overlay" .bootstrap_provider }}
machinedeployment:
  machinedeployment-def-overlay: capd-machinedeployment-def-overlay
  machinetemplate-resource-overlay: DockerMachineTemplate-resource-MD-overlay
  configtemplate-resource-overlay: {{ printf "capd-%s-configtemplate-resource-overlay" .bootstrap_provider }}
  machinedeployment-resource-overlay: capd-machinedeployment-resource-overlay
{{- end -}}


{{- define "capd-controlplane-def-overlay" -}}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

control_plane_replicas: 1
{{- include "capd-sylva-longhorn-disks" . -}}

{{- end -}}


{{- define "capd-machinedeployment-def-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machinedeployment_def := index . 1 -}}

{{- include "capd-sylva-longhorn-disks" . -}}

{{- end -}}


{{- define "capd-machinedeployment-resource-overlay" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain

{{- end -}}


{{- define "DockerCluster-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if eq $envAll.Values.capi_providers.bootstrap_provider "cabpr" }}
spec:
  loadBalancer:
    customHAProxyConfigTemplateRef:
      name: {{ $envAll.Values.name }}-lb-config
  {{- end }}

{{- end -}}
