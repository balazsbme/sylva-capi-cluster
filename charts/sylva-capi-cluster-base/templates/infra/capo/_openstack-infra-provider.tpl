{{- define "capo-infra-provider" -}}
cluster-kind: OpenStackCluster
machinetemplate-kind: OpenStackMachineTemplate
controlplane:
  x-cluster-resource-overlay: OpenStackCluster-resource-overlay
  additional-resources: capo-controlplane-additional-resources
  machinetemplate-resource-overlay: OpenStackMachineTemplate-resource-CP-overlay
  controlplane-resource-overlay: {{ printf "capo-%s-controlplane-resource-overlay" .bootstrap_provider }}
machinedeployment:
  machinedeployment-def-overlay: capo-machinedeployment-def-overlay
  additional-resources: capo-machinedeployment-additional-resources
  machinetemplate-resource-overlay: OpenStackMachineTemplate-resource-MD-overlay
  configtemplate-resource-overlay: {{ printf "capo-%s-configtemplate-resource-overlay" .bootstrap_provider }}
  machinedeployment-resource-overlay: capo-machinedeployment-resource-overlay
{{- end -}}


{{- define "capo-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

{{ include "OpenStackIdentityReferenceSecret" (tuple $envAll (printf "%s-capo-cloud-config" $envAll.Values.name) $envAll.Values.capo.clouds_yaml) }}

{{- end -}}


{{- define "capo-machinedeployment-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{/*********** Create the Secret containing the particular OpenStack cloudrc file data for this MD, if defined */}}
  {{ if $machine_deployment_def | dig "capo" "identity_ref_secret" "clouds_yaml" nil }}
{{ include "OpenStackIdentityReferenceSecret" (tuple $envAll $machine_deployment_def.capo.identity_ref_secret.name $machine_deployment_def.capo.identity_ref_secret.clouds_yaml) }}
  {{ end }}

{{- end -}}


{{- define "capo-machinedeployment-def-overlay" -}}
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


{{- define "capo-machinedeployment-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{ if $machine_deployment_def.capo.failure_domain }}
spec:
  template:
    spec:
      failureDomain: {{ $machine_deployment_def.capo.failure_domain }}
  {{ end }}
{{- end -}}

{{- define "OpenStackCluster-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}
{{ include "check-cluster-name" (tuple $envAll $envAll.Values.name $envAll.Values.check_cluster_name) }}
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
