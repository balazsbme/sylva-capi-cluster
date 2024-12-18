{{- define "capv-controlplane-infra-provider" -}}
machine-template-kind: VSphereMachineTemplate
machine-template-spec: VSphereMachineTemplateSpec-CP
cluster-kind: VSphereCluster
infra-x-cluster-resource: vsphere-cluster-spec
{{- end -}}

{{- define "capv-machinedeployment-infra-provider" -}}
machine-deployment-def: "capv-machine-deployment-def-overwrite"
machine-template-kind: VSphereMachineTemplate
machine-template-spec: VSphereMachineTemplateSpec-MD
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
configtemplate-resource: {{ printf "capv-%s-configtemplate-resource-hook" .bootstrap_provider }}
{{- end }}
cluster-kind: VSphereCluster
cluster-spec: vsphere-cluster-overwrite
{{- end -}}

{{- define "capv-machine-deployment-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
  {{- $labels := index . 3 -}}

  {{- $additional_resources := list -}}

  {{- $_ := mergeOverwrite $machine_deployment_def.machine_deployment_spec (include "vsphere-machine-deployment-spec" . | fromYaml) -}}

  {{- dict "machine-deployment-def" $machine_deployment_def
         "additional-resources" $additional_resources
    | toYaml -}}
{{- end -}}

{{- define "vsphere-machine-deployment-spec" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}

{{- define "vsphere-cluster" -}}
spec:
  controlPlaneEndpoint:
    host: {{ .Values.cluster_virtual_ip }}
    port: 6443
  identityRef:
    kind: Secret
    name: {{ .Values.name }}
  server: {{ .Values.capv.server }}
  thumbprint: {{ .Values.capv.tlsThumbprint }}
{{- end -}}

{{- define "vsphere-cluster-overwrite" -}}
  {{- $envAll := index . 0 -}}
  {{- $x_cluster_resource := index . 1 -}}

  {{- $x_cluster_resource := mergeOverwrite $x_cluster_resource (include "vsphere-cluster" $envAll | fromYaml) -}}

  {{- $x_cluster_resource | toJson -}}
{{- end -}}
