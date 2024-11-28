{{- define "capo-controlplane-infra-provider" -}}
machine-template-kind: OpenStackMachineTemplate
machine-template-spec: OpenStackMachineTemplateSpec-CP
cluster-kind: OpenStackCluster
cluster-spec: openstack-cluster-overwrite
{{- end -}}

{{- define "capo-machinedeployment-infra-provider" -}}
machine-deployment-def: "capo-machine-deployment-def-overwrite" #TODO : sortir machine_deployment_spec dans un template à part
machine-template-kind: OpenStackMachineTemplate
machine-template-spec: OpenStackMachineTemplateSpec-MD
cluster-kind: OpenStackCluster
cluster-spec: openstack-cluster-overwrite
{{- end -}}

{{- define "capo-machine-deployment-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
  {{- $labels := index . 3 -}}

  {{- $additional_resources := list -}}

  {{/*********** Set the default machine_deployments.X.capo.identity_ref_secret.name, if not specifically defined for CAPO MD
  and create the Secret containing the particular OpenStack cloudrc file data for this MD, if defined */}}
  {{ if not $machine_deployment_def.capo.identity_ref_secret }}
  {{- $_ := mergeOverwrite $machine_deployment_def.capo (dict "identity_ref_secret" (dict "name" (printf "%s-capo-cloud-config" $envAll.Values.name))) -}}
  {{ else if $machine_deployment_def.capo.identity_ref_secret.clouds_yaml }}
    {{ if not $machine_deployment_def.capo.identity_ref_secret.name }}
    {{- $_ := mergeOverwrite $machine_deployment_def.capo.identity_ref_secret (dict "name" (printf "%s-capo-cloud-config" (printf "%s-%s" $envAll.Values.name $machine_deployment_name))) -}}
    {{ end }}
    {{- $additional_resources := append $additional_resources (tuple $envAll $machine_deployment_def.capo.identity_ref_secret.name $machine_deployment_def.capo.identity_ref_secret.clouds_yaml | include "OpenStackIdentityReferenceSecret" | fromYaml) }}
  {{ end }}

  {{- $_ := mergeOverwrite $machine_deployment_def.machine_deployment_spec (include "openstack-machine-deployment-spec" . | fromYaml) -}}

  {{- dict "machine-deployment-def" $machine_deployment_def
         "additional-resources" $additional_resources
    | toJson -}}
{{- end -}}

{{- define "openstack-machine-deployment-spec" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
template:
  spec:
  {{ if $machine_deployment_def.capo.failure_domain }}
    failureDomain: {{ $machine_deployment_def.capo.failure_domain }}
  {{ end }}
{{- end -}}

{{- define "openstack-cluster" -}}
spec:
  externalNetwork:
    id: {{ .Values.capo.network_id }}
  network:
    id: {{ .Values.capo.network_id }}
  apiServerFixedIP: {{ eq .Values.cluster_public_ip "" | ternary .Values.cluster_virtual_ip .Values.cluster_public_ip }}
  identityRef:
    cloudName: capo_cloud
    name: {{ .Values.name }}-capo-cloud-config
  managedSecurityGroups:
    allowAllInClusterTraffic: true
  disableAPIServerFloatingIP: true
  tags:
  - {{ .Values.capo.resources_tag }}
  {{ if .Values.capo.control_plane_az }}
  controlPlaneAvailabilityZones: {{ .Values.capo.control_plane_az | toJson }}
  {{ end }}
{{- end -}}

{{- define "openstack-cluster-overwrite" -}}
  {{- $envAll := index . 0 -}}
  {{- $x_cluster_resource := index . 1 -}}

  {{- $x_cluster_resource := mergeOverwrite $x_cluster_resource (include "openstack-cluster" $envAll | fromYaml) -}}

  {{- $x_cluster_resource | toJson -}}
{{- end -}}
