{{ define "OpenStackMachineTemplateSpec-CP" }}
cloudName: capo_cloud
flavor: {{ pluck "flavor_name" .Values.capo (.Values.control_plane.capo | default dict) | last }}
identityRef:
  kind: Secret
  name: {{ .Values.name }}-capo-cloud-config
{{ include "capo-image" (tuple . ".capo/.control_plane.capo" (mergeOverwrite (deepCopy .Values.capo) (deepCopy .Values.control_plane.capo))) }}
sshKeyName: {{ .Values.capo.ssh_key_name }}
serverGroupID: {{ .Values.control_plane.capo.server_group_id | required "you need to set a Nova server group UUID in control_plane.capo.server_group_id" }}
securityGroups:
{{- range .Values.control_plane.capo.security_group_names }}
  - name: {{ . }}
{{ end }}
{{- if .Values.control_plane.capo.additional_security_group_names }}
{{- range .Values.control_plane.capo.additional_security_group_names }}
  - name: {{ . }}
{{ end }}
{{- end }}
ports:
  - network:
      id: {{ .Values.capo.network_id }}
    allowedAddressPairs:
    {{- if .Values.capo.extra }}
      {{- if .Values.capo.extra.allowed_address_pairs }}
        {{- range .Values.capo.extra.allowed_address_pairs }}
      - ipAddress: {{ .ip | quote }}
        {{- if .mac }}
        macAddress: {{ .mac | lower | quote }}
        {{- end -}}
        {{- end -}}
      {{- end }}
    {{- end }}
      - ipAddress: {{ .Values.cluster_virtual_ip }}
    {{- if (or .Values.metallb.bgp_lbs .Values.metallb.l2_lbs) }}
      {{- range (concat (.Values.metallb.bgp_lbs.address_pools | default list) (.Values.metallb.l2_lbs.address_pools | default list) ) }}
        {{- range .addresses -}}
          {{- if regexMatch "^[0-9.]*-[0-9.]*$" . -}}
            {{- $range := split "-" . }}
            {{- $firstIPBits := split "." $range._0 -}}
            {{- $lastIPBits := split "." $range._1 }}
            {{- range untilStep ($firstIPBits._3 | int) ($lastIPBits._3 | add1 | int) 1 }}
      - ipAddress: {{ $firstIPBits._0 }}.{{ $firstIPBits._1 }}.{{ $firstIPBits._2 }}.{{ . }}
            {{- end -}}
          {{- else }}
            {{- if regexMatch "^[0-9.]*/[0-9.]*$" . }}
              {{- $range := split "/" . }}
              {{- $ip_add := $range._0 }}
              {{- if ne $ip_add $.Values.cluster_virtual_ip }}
      - ipAddress: {{ $ip_add }}
              {{- end }}
            {{- end }}
          {{- end }}
        {{- end }}
      {{- end }}
    {{- end }}
{{- range $cp_network_interface_name, $cp_network_interface_def := .Values.control_plane.network_interfaces }}
{{- if $cp_network_interface_def.network_id }}
  - network:
      id: {{ $cp_network_interface_def.network_id }}
    vnicType: {{ $cp_network_interface_def.vnic_type }}
    allowedAddressPairs: {{ $cp_network_interface_def.allowed_address_pairs | toYaml | nindent 6 }}
    disablePortSecurity: {{ $cp_network_interface_def.disable_port_security }}
    securityGroupFilters: {{ $cp_network_interface_def.security_group_filters | toYaml | nindent 6 }}
    description: {{ $cp_network_interface_name }}
{{- end }}
{{- end }}
{{ if (or .Values.capo.rootVolume .Values.control_plane.capo.rootVolume) }}
rootVolume:
  diskSize: {{ (mergeOverwrite .Values.capo.rootVolume (.Values.control_plane.capo.rootVolume | default dict)).diskSize | int }}
  volumeType: {{ (mergeOverwrite .Values.capo.rootVolume (.Values.control_plane.capo.rootVolume | default dict)).volumeType }}
{{ end }}
{{ end }}
