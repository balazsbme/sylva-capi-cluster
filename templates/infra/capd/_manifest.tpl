{{- define "capd-controlplane-infra-provider" -}}
controlplane-def: capd-controlplane-def-hook
machinetemplate-kind: DockerMachineTemplate
machinetemplate-resource: DockerMachineTemplateResource-CP-hook
cluster-kind: DockerCluster
x-cluster-resource: docker-cluster-resource-hook
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
controlplane-resource: {{ printf "capd-%s-controlplane-resource-hook" .bootstrap_provider }}
{{- end }}
{{- end -}}

{{- define "capd-machinedeployment-infra-provider" -}}
machinetemplate-kind: DockerMachineTemplate
machinetemplate-resource: DockerMachineTemplateResource-MD-hook
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
configtemplate-resource: {{ printf "capd-%s-configtemplate-resource-hook" .bootstrap_provider }}
{{- end }}
machinedeployment-resource: capd-machinedeployment-resource
cluster-kind: DockerCluster
x-cluster-resource: docker-cluster-resource-hook
{{- end -}}


{{- define "capd-controlplane-def-hook" -}}
  {{- $envAll := first . -}}
  {{- $control_plane_def := index . 1 -}}

control_plane_replicas: 1

{{- end -}}


{{- define "capd-machinedeployment-resource" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_def := index . 1 -}}

# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain

{{- end -}}


{{- define "docker-cluster-resource-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

  {{- if eq $envAll.Values.capi_providers.bootstrap_provider "cabpr" }}
spec:
  loadBalancer:
    customHAProxyConfigTemplateRef:
      name: {{ $envAll.Values.name }}-lb-config
  {{- end }}

{{- end -}}
