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
      {{- if not (empty $additional_volumes) }}
      additionalBlockDevices:
      {{- range $vol_name, $vol_def := $additional_volumes }}
        {{- if eq $vol_name "root" }}
          {{- fail (printf "additional_volumes.%s: 'root' is a reserved volume name and cannot be used" $vol_name) }}
        {{- end }}
        - name: {{ $vol_name }}
          sizeGiB: {{ $vol_def.sizeGiB }}
          storage:
            type: {{ (default dict $vol_def.storage).type | default "Volume" }}
            {{- if (default dict $vol_def.storage).volume }}
            volume:
              {{- if (default dict $vol_def.storage.volume).type }}
              type: {{ (default dict $vol_def.storage.volume).type }}
              {{- end }}
              {{- $az := (default dict $vol_def.storage.volume).availabilityZone }}
              {{- if $az }}
                {{- if eq ($az.from | default "Name") "Name" }}
                  {{- if not $az.name }}
                    {{- fail (printf "additional_volumes.%s: availabilityZone 'name' must be set when 'from' is 'Name'" $vol_name) }}
                  {{- end }}
                {{- else if eq $az.from "Machine" }}
                  {{- if $az.name }}
                    {{- fail (printf "additional_volumes.%s: availabilityZone 'name' must NOT be set when 'from' is 'Machine'" $vol_name) }}
                  {{- end }}
                {{- end }}
              availabilityZone:
                from: {{ $az.from | default "Name" }}
                {{- if $az.name }}
                name: {{ $az.name }}
                {{- end }}
              {{- end }}
            {{- end }}
      {{- end }}
      {{- end }}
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
      {{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
      {{- $_ := set $machine_network_interface_def "description" $machine_network_interface_name }}
        - {{ $machine_network_interface_def | toYaml | nindent 10 }}
      {{- end }}
      {{- if (or $envAll.Values.capo.rootVolume $machine_capo_specs.rootVolume) }}
      rootVolume:
        sizeGiB: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($machine_capo_specs.rootVolume | default dict)).diskSize | int }}
        type: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($machine_capo_specs.rootVolume | default dict)).volumeType }}
      {{- end }}
{{- end -}}
