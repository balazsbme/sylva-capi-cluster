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
    machine_deployment_default:
      capo:
        server_group_id: foo
        security_group_names:
        - capo-cluster-security-group-worker
        additional_security_group_names:
        - capo-cluster-security-group-worker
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
    apiVersion: infrastructure.cluster.x-k8s.io/...
    kind: OpenStackMachineTemplate
    metadata:
      name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ tuple $envAll $machine_deployment_name $machine_deployment_def | include "OpenStackMachineTemplateSpec-MD" | sha1sum | trunc 10 }}
    spec:
      template:
        spec:
    {{ tuple $envAll $machine_deployment_name $machine_deployment_def | include "OpenStackMachineTemplateSpec-MD" | indent 6 }}


return: |
  Renders the machine_deployments.X.network_interfaces for what's needed in CAPO only:
    apiVersion: infrastructure.cluster.x-k8s.io/...
    kind: OpenStackMachineTemplate
    metadata:
      name: workload-cluster-md-md0-b042ca2f6f
    :
    spec:
      template:
        spec:
          flavor: m1.large
          identityRef:
            cloudName: capo_cloud
            name: workload-cluster-capo-cloud-config
          image: Ubuntu 20.04 Pack
          sshKeyName: sylva
          serverGroup:
            id: foo
          securityGroups:
          - filter:
              name: default
          - filter:
              name: capo-cluster-security-group-worker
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
{{- define "OpenStackMachineTemplate-resource-MD-overlay" -}}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_def := index . 1 -}}

{{- $machine_network_interfaces := $machine_deployment_def.network_interfaces -}}
{{- $machine_capo_specs := $machine_deployment_def.capo -}}

spec:
  template:
    spec:
      {{- $additional_volumes := (mergeOverwrite (deepCopy ($envAll.Values.capo.additional_volumes | default dict)) ($machine_deployment_def.capo.additional_volumes | default dict)) }}
      {{ include "capo-additional-block-devices" $additional_volumes | nindent 6 }}
      flavor: {{ pluck "flavor_name" $envAll.Values.capo $machine_capo_specs | last }}
      configDrive: {{ pluck "configDrive" $envAll.Values.capo  $machine_capo_specs | last | default true }}
      identityRef:
        cloudName: capo_cloud
        name: {{ $machine_capo_specs.identity_ref_secret.name }}
      {{ include "capo-image" (tuple $envAll (printf ".capo/.machine_deployment_default.capo/.machine_deployments.%s.capo" $machine_deployment_def.machinedeployment_name) (mergeOverwrite (deepCopy $envAll.Values.capo) (deepCopy $machine_capo_specs))) | nindent 6 }}
      sshKeyName: {{ $envAll.Values.capo.ssh_key_name }}
      serverGroup:
        id: {{ $machine_capo_specs.server_group_id | required "you need to set a Nova server group UUID in machine_deployment_defaults.capo.server_group_id or machine_deployment.xxxx.capo.server_group_id" }}
      ports:
        - network:
            id: {{ $machine_capo_specs.network_id | default $envAll.Values.capo.network_id }}
          description: primary
          {{- if $machine_capo_specs.disablePortSecurity }}
          disablePortSecurity: true
          {{- else }}
          securityGroups:
            - filter:
                name: k8s-cluster-{{ $envAll.Release.Namespace }}-{{ $envAll.Values.name }}-secgroup-worker
          {{- range $machine_capo_specs.security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- if $machine_capo_specs.additional_security_group_names }}
          {{- range $machine_capo_specs.additional_security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- end }}
          {{- end }}
          allowedAddressPairs:
            {{ tuple $envAll "MD" | include "compute-allowed-address-pair" | nindent 12 }}
      {{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
        - description: {{ $machine_network_interface_name }}
          {{- if $machine_network_interface_def.network }}
          network:
            {{- $machine_network_interface_def.network | toYaml | nindent 12 }}
          {{- end }}
          {{- if $machine_network_interface_def.vnicType }}
          vnicType: {{ $machine_network_interface_def.vnicType }}
          {{- end }}
          {{- if $machine_network_interface_def.fixedIPs }}
          fixedIPs:
            {{- $machine_network_interface_def.fixedIPs | toYaml | nindent 12 }}
          {{- end }}
          {{- if or $machine_capo_specs.disablePortSecurity $machine_network_interface_def.disablePortSecurity }}
          disablePortSecurity: true
          {{- else }}
          {{- if $machine_network_interface_def.securityGroups }}
          securityGroups:
            {{- range $machine_network_interface_def.securityGroups }}
            - filter:
                name: {{ . }}
            {{- end }}
          {{- end }}
          {{- end }}
          {{- if $machine_network_interface_def.subnets }}
          subnets:
            {{- $machine_network_interface_def.subnets | toYaml | nindent 12 }}
          {{- end }}
          {{- if $machine_network_interface_def.tags }}
          tags:
            {{- $machine_network_interface_def.tags | toYaml | nindent 12 }}
          {{- end }}
      {{- end }}
      {{- if (or $envAll.Values.capo.rootVolume $machine_capo_specs.rootVolume) }}
      rootVolume:
        sizeGiB: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($machine_capo_specs.rootVolume | default dict)).diskSize | int }}
        type: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($machine_capo_specs.rootVolume | default dict)).volumeType }}
      {{- end }}
{{- end -}}
