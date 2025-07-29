{{ define "OpenStackMachineTemplate-resource-CP-overlay" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

spec:
  template:
    spec:
      {{- $additional_volumes := (mergeOverwrite (deepCopy ($envAll.Values.capo.additional_volumes | default dict)) ($control_plane_def.capo.additional_volumes | default dict)) }}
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
          allowedAddressPairs:
          {{- if $envAll.Values.capo.extra }}
            {{- if $envAll.Values.capo.extra.allowed_address_pairs }}
              {{- range $envAll.Values.capo.extra.allowed_address_pairs }}
            - ipAddress: {{ .ip | quote }}
              {{- if .mac }}
              macAddress: {{ .mac | lower | quote }}
              {{- end -}}
              {{- end -}}
            {{- end }}
          {{- end }}
            - ipAddress: {{ $envAll.Values.cluster_virtual_ip }}
          {{- if (or $envAll.Values.metallb.bgp_lbs $envAll.Values.metallb.l2_lbs) }}
            {{- range $address_pool_name, $address_pool := (mergeOverwrite (deepCopy ($envAll.Values.metallb.bgp_lbs.address_pools | default dict)) ($envAll.Values.metallb.l2_lbs.address_pools | default dict) ) }}
              {{- range $address_pool.addresses -}}
                {{- if regexMatch "^[0-9.]*-[0-9.]*$" . -}}
                  {{- $range := split "-" . }}
                  {{- $firstIPBits := split "." $range._0 -}}
                  {{- $lastIPBits := split "." $range._1 }}
                  {{- range untilStep ($firstIPBits._3 | int) ($lastIPBits._3 | add1 | int) 1 }}
            - ipAddress: {{ $firstIPBits._0 }}.{{ $firstIPBits._1 }}.{{ $firstIPBits._2 }}.{{ . }}
                  {{- end -}}
                {{- else }}
                  {{- if regexMatch "^[0-9.]*/[0-9.]*$" . }}
                    {{- $ip_add_cidr := . }}
                    {{- $ip_add := (split "/" .)._0 }}
                    {{- if ne $ip_add $envAll.Values.cluster_virtual_ip }}
            - ipAddress: {{ $ip_add_cidr }}
                    {{- end }}
                  {{- end }}
                {{- end }}
              {{- end }}
            {{- end }}
          {{- end }}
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
