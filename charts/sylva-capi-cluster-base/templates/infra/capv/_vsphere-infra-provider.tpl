{{- define "capv-infra-provider" -}}
cluster-kind: VSphereCluster
machinetemplate-kind: VSphereMachineTemplate
controlplane:
  x-cluster-resource-overlay: VSphereCluster-resource-overlay
  additional-resources: capv-controlplane-additional-resources
  machinetemplate-resource-overlay: VSphereMachineTemplate-resource-CP-overlay
  controlplane-resource-overlay: {{ printf "capv-%s-controlplane-resource-overlay" .bootstrap_provider }}
machinedeployment:
  machine-deployment-def-overlay: "capv-machine-deployment-def-overlay"
  machinedeployment-resource-overlay: capv-machinedeployment-resource-overlay
  configtemplate-resource-overlay: {{ printf "capv-%s-configtemplate-resource-overlay" .bootstrap_provider }}
{{- end -}}


{{- define "capv-machine-deployment-def-overlay" -}}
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

{{- define "capv-machinedeployment-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}
# TODO: check if CAPV could use MachineDeployment.spec.template.spec.failureDomain equal to VSphereDeploymentZone.infrastructure.cluster.x-k8s.io name
# since VSphereMachine does support it
# per https://doc.crds.dev/github.com/kubernetes-sigs/cluster-api-provider-vsphere/infrastructure.cluster.x-k8s.io/VSphereMachine/v1beta1@v1.6.1#spec-failureDomain
{{- end -}}

{{- define "VSphereCluster-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  controlPlaneEndpoint:
    host: {{ $envAll.Values.cluster_virtual_ip }}
    port: 6443
  identityRef:
    kind: Secret
    name: {{ $envAll.Values.name }}
  server: {{ $envAll.Values.capv.server }}
  thumbprint: {{ $envAll.Values.capv.tlsThumbprint }}
{{- end -}}


{{- define "capv-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- if (tuple . "base" | include "in-resource-groups") -}}
{{- include "capv-secret" $envAll -}}
  {{ end }}

{{- end -}}
