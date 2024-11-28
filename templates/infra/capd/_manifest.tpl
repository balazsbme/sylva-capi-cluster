{{- define "capd-controlplane-infra-provider" -}}
control-plane-def: capd-control-plane-def-overwrite
machine-template-kind: DockerMachineTemplate
machine-template-spec: DockerMachineTemplateSpec
cluster-kind: DockerCluster
cluster-spec: docker-cluster-spec
{{- end -}}

{{- define "capd-machinedeployment-infra-provider" -}}
machine-deployment-def: "capd-machine-deployment-def-overwrite"
machine-template-kind: DockerMachineTemplate
machine-template-spec: DockerMachineTemplateSpec
cluster-kind: DockerCluster
cluster-spec: docker-cluster-spec
{{- end -}}


{{- define "capd-control-plane-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $labels := index . 2 -}}

  {{- $additional_resources := list -}}

  {{- $_ := set $control_plane_def "control_plane_replicas" 1 -}}

  {{- dict "control-plane-def" $control_plane_def
         "additional-resources" $additional_resources
    | toJson -}}

{{- end -}}


{{- define "capd-machine-deployment-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
  {{- $labels := index . 3 -}}

  {{- $additional_resources := list -}}

  {{- $_ := mergeOverwrite $machine_deployment_def.machine_deployment_spec (include "docker-machine-deployment-spec" . | fromYaml) -}}

  {{- dict "machine-deployment-def" $machine_deployment_def
         "additional-resources" $additional_resources
    | toJson -}}
{{- end -}}


{{- define "docker-machine-deployment-spec" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}

{{- define "docker-cluster" -}}
{{- if eq .Values.capi_providers.bootstrap_provider "cabpr" }}
spec:
  loadBalancer:
    customHAProxyConfigTemplateRef:
      name: {{ .Values.name }}-lb-config
{{- end }}
{{- end -}}

{{- define "docker-cluster-overwrite" -}}
  {{- $envAll := index . 0 -}}
  {{- $x_cluster_resource := index . 1 -}}

  {{- $x_cluster_resource := mergeOverwrite $x_cluster_resource (include "docker-cluster" $envAll | fromYaml) -}}

  {{- $x_cluster_resource | toJson -}}
{{- end -}}
