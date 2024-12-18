{{- define "capo-controlplane-infra-provider" -}}
machinetemplate-kind: OpenStackMachineTemplate
machinetemplate-resource: OpenStackMachineTemplateResource-controlplane-hook
cluster-kind: OpenStackCluster
x-cluster-resource: openstack-cluster-resource-hook
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
controlplane-resource: {{ printf "capo-%s-controlplane-resource-hook" .bootstrap_provider }}
{{- end }}
{{- end -}}

{{- define "capo-machinedeployment-infra-provider" -}}
machinedeployment-def: capo-machinedeployment-def-hook
additional-resources: capo-machinedeployment-additional-resources
machinetemplate-kind: OpenStackMachineTemplate
machinetemplate-resource: OpenStackMachineTemplateSpec-machinedeployment-hook
{{- if eq .bootstrap_provider "cabpk" }} {{/* TODO : temporary waiting other implementations */}}
configtemplate-resource: {{ printf "capo-%s-configtemplate-resource-hook" .bootstrap_provider }}
{{- end }}
machinedeployment-resource: capo-machinedeployment-resource-hook
cluster-kind: OpenStackCluster
cluster-spec: openstack-cluster-resource-hook
{{- end -}}


{{- define "capo-machinedeployment-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{/*********** Create the Secret containing the particular OpenStack cloudrc file data for this MD, if defined */}}
  {{ if $machine_deployment_def | dig "capo" "identity_ref_secret" "clouds_yaml" nil }}
{{ include "OpenStackIdentityReferenceSecret" (tuple $envAll $machine_deployment_def.capo.identity_ref_secret.name $machine_deployment_def.capo.identity_ref_secret.clouds_yaml) }}
  {{ end }}

{{- end -}}


{{- define "capo-machinedeployment-def-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

capo:
  identity_ref_secret:
  {{/*********** Set the default machine_deployments.X.capo.identity_ref_secret.name, if not specifically defined for CAPO MD */}}
  {{ if not $machine_deployment_def.capo.identity_ref_secret }}
    name: {{ printf "%s-capo-cloud-config" $envAll.Values.name }}
  {{ else if $machine_deployment_def.capo.identity_ref_secret.clouds_yaml }}
    {{ if not $machine_deployment_def.capo.identity_ref_secret.name }}
    name: {{ printf "%s-capo-cloud-config" (printf "%s-%s" $envAll.Values.name $machine_deployment_def.machinedeployment_name) }}
    {{ end }}
  {{ end }}

{{- end -}}


{{- define "capo-machinedeployment-resource-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{ if $machine_deployment_def.capo.failure_domain }}
spec:
  template:
    spec:
      failureDomain: {{ $machine_deployment_def.capo.failure_domain }}
  {{ end }}
{{- end -}}

{{- define "openstack-cluster-resource-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  externalNetwork:
    id: {{ $envAll.Values.capo.network_id }}
  network:
    id: {{ $envAll.Values.capo.network_id }}
  apiServerFixedIP: {{ eq $envAll.Values.cluster_public_ip "" | ternary $envAll.Values.cluster_virtual_ip $envAll.Values.cluster_public_ip }}
  identityRef:
    cloudName: capo_cloud
    name: {{ $envAll.Values.name }}-capo-cloud-config
  managedSecurityGroups:
    allowAllInClusterTraffic: true
  disableAPIServerFloatingIP: true
  tags:
  - {{ $envAll.Values.capo.resources_tag }}
  {{ if $envAll.Values.capo.control_plane_az }}
  controlPlaneAvailabilityZones: {{ $envAll.Values.capo.control_plane_az | toJson }}
  {{ end }}
{{- end -}}
