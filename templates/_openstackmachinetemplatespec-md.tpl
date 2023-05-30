{{/*
abstract: |
  Returns the complete OpenStackMachineTemplate.spec.template.spec

values: |
  tuple $envAll $machine_deployment_def.network_interfaces

usage: |
  In values.yaml:
    name: workload-cluster
    worker_machine_image: "Ubuntu 20.04 Pack"
    capo:
      flavor_name: m1.large
      worker_flavor_name: m1.large
      ssh_key_name: sylva
      network_id: 489b1587-4aa4-49b2-be56-62af67efa68f
      worker_servergroup_id: foo 
      worker_security_group_name: capo-cluster-security-group-worker
    :
    machine_deployments:
      md0:
        :
        network_interfaces:
          secondary:
            network_id: c314d52c-80fe-42b6-9092-55be383d1951
            vnic_type: direct

  Inside XMachineTemplate-MD named template:
    {{- range $machine_deployment_name, $machine_deployment_def := $envAll.Values.machine_deployments }}
    apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
    kind: OpenStackMachineTemplate
    metadata:
      name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ tuple $envAll $machine_deployment_def.identity_ref_secret $machine_deployment_def.network_interfaces | include "OpenStackMachineTemplateSpec-MD" | sha1sum }}
    spec:
      template:
        spec:
    {{ tuple $envAll $machine_deployment_def.identity_ref_secret $machine_deployment_def.network_interfaces | include "OpenStackMachineTemplateSpec-MD" | indent 6 }}

return: |
  Renders the machine_deployments.X.network_interfaces for what's needed in CAPO only:
    apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
    kind: OpenStackMachineTemplate
    metadata:
      name: workload-cluster-md-md0-b042ca2f6f97f102ece013517aa67306a9caf705
    :
    spec:
      template:
        spec:
          cloudName: capo_cloud
          flavor: m1.large
          identityRef:
            kind: Secret
            name: workload-cluster-cloud-config
          image: Ubuntu 20.04 Pack
          sshKeyName: sylva
          serverGroupID: foo
          securityGroups:
            - name: default
            - name: capo-cluster-security-group-worker
          ports:
            - network:
                id: 489b1587-4aa4-49b2-be56-62af67efa68f
              description: primary
            :
            - network:
                id: c314d52c-80fe-42b6-9092-55be383d1951
              vnicType: direct
              description: secondary
*/}}
{{- define "OpenStackMachineTemplateSpec-MD" -}}
{{- $envAll := index . 0 -}}
{{- $machine_identity_ref_secret := index . 1 -}}
{{- $machine_network_interfaces := index . 2 -}}
cloudName: capo_cloud
flavor: {{  $envAll.Values.capo.worker_flavor_name | default $envAll.Values.capo.flavor_name }}
identityRef:
  kind: Secret
  name: {{ $machine_identity_ref_secret }}
image: {{ $envAll.Values.worker_machine_image | default $envAll.Values.image }}
sshKeyName: {{ $envAll.Values.capo.ssh_key_name }}
serverGroupID: {{ $envAll.Values.capo.worker_servergroup_id }}
securityGroups:
  - name: default
  - name: {{ $envAll.Values.capo.worker_security_group_name }}
ports:
  - network:
      id: {{ $envAll.Values.capo.network_id }}
    description: primary
# TODO: check if .Values.capo.additional_networks should be superseeded by .Values.machine_deployments.X.network_interfaces
{{- if $envAll.Values.capo.additional_networks.virtio_network_id }}
  - network:
      id: {{ $envAll.Values.capo.additional_networks.virtio_network_id }}
    vnicType: "normal"
    description: additional_virtio
{{- else if $envAll.Values.capo.additional_networks.direct_network_id }}
  - network:
      id: {{ $envAll.Values.capo.additional_networks.direct_network_id }}
    vnicType: "direct"
    description: additional_direct
{{- end }}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
{{- if $machine_network_interface_def.network_id }}
  - network:
      id: {{ $machine_network_interface_def.network_id }}
    vnicType: {{ $machine_network_interface_def.vnic_type }}
    description: {{ $machine_network_interface_name }}
{{- end }}
{{- end }}
{{- if $envAll.Values.capo.rootVolume }}
rootVolume:
  diskSize: {{ $envAll.Values.capo.rootVolume.diskSize | int }}
  volumeType: {{ $envAll.Values.capo.rootVolume.volumeType }}
{{- end }}
{{- end -}}
