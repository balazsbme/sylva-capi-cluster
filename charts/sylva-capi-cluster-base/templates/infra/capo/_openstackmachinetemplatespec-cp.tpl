{{ define "OpenStackMachineTemplate-resource-CP-overlay" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

spec:
  template:
    spec:
      {{- $additional_volumes := (mergeOverwrite (deepCopy ($envAll.Values.capo.additional_volumes | default dict)) ($control_plane_def.capo.additional_volumes | default dict)) }}
      {{ include "capo-additional-block-devices" $additional_volumes | nindent 6 }}
      flavor: {{ pluck "flavor_name" $envAll.Values.capo ($control_plane_def.capo | default dict) | last }}
      configDrive: {{ pluck "configDrive" $envAll.Values.capo ($control_plane_def.capo | default dict) | last | default true }}
      identityRef:
        cloudName: capo_cloud
        name: {{ $envAll.Values.name }}-capo-cloud-config
      {{ include "capo-image" (tuple $envAll ".capo/.control_plane.capo" (mergeOverwrite (deepCopy $envAll.Values.capo) (deepCopy $control_plane_def.capo))) | nindent 6 }}
      sshKeyName: {{ $envAll.Values.capo.ssh_key_name }}
      serverGroup:
        id: {{ $control_plane_def.capo.server_group_id | required "you need to set a Nova server group UUID in control_plane.capo.server_group_id" }}
      ports:
        - network:
            id: {{ $envAll.Values.capo.network_id }}
          {{- if not $envAll.Values.capo.disablePortSecurity }}
          {{/*********** Port security enabled: add CAPI-managed security groups plus any user-defined groups */}}
          securityGroups:
            - filter:
                name: k8s-cluster-{{ $envAll.Release.Namespace }}-{{ $envAll.Values.name }}-secgroup-controlplane
          {{- range $control_plane_def.capo.security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- if $control_plane_def.capo.additional_security_group_names }}
          {{- range $control_plane_def.capo.additional_security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- end }}
          {{- else }}
          {{/*********** When port security IS disabled at cluster level, only add explicitly configured security groups */}}
          {{- if or $control_plane_def.capo.security_group_names $control_plane_def.capo.additional_security_group_names }}
          securityGroups:
          {{- range $control_plane_def.capo.security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- range $control_plane_def.capo.additional_security_group_names }}
            - filter:
                name: {{ . }}
          {{ end }}
          {{- end }}
          {{- end }}
          allowedAddressPairs:
            {{ tuple $envAll "CP" | include "compute-allowed-address-pair" | nindent 12 }}
      {{- range $cp_network_interface_name, $cp_network_interface_def := $control_plane_def.network_interfaces }}
        {{- $_ := set $cp_network_interface_def "description" $cp_network_interface_name }}
        - {{ $cp_network_interface_def | toYaml | nindent 10 }}
      {{- end }}
      {{ if (or $envAll.Values.capo.rootVolume $control_plane_def.capo.rootVolume) }}
      rootVolume:
        sizeGiB: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($control_plane_def.capo.rootVolume | default dict)).diskSize | int }}
        type: {{ (mergeOverwrite (deepCopy ($envAll.Values.capo.rootVolume | default dict)) ($control_plane_def.capo.rootVolume | default dict)).volumeType }}
      {{ end }}

{{ end }}
