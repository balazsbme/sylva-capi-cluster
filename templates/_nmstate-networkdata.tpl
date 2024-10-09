{{- /* This file contains named templates used to generate BMH networkdata in a DHCP-less context */}}


{{- /* This function retrieves the matching cp/md definition for a given bmh (according to labels)
It takes as parameter:
 - complete cluster definition (typically $envAll)
 - curent bmh name
 - current bmh definition
It will fail if:
 - no match is found
 - more than one cp/md matches
*/}}
{{- define "getMatchingMachineForBmh" }}
{{- $envAll := index . 0 -}}
{{- $bmh_name := index . 1 -}}
{{- $bmh_values := index . 2 -}}

{{- $matching_machine_group_values := dict }}
{{- $machine_groups := dict "control-plane" $envAll.Values.control_plane }}
{{- range $md_name, $md_values := $envAll.Values.machine_deployments }}
    {{- $md_merged_values := mergeOverwrite $envAll.Values.machine_deployment_default $md_values }}
    {{- $machine_groups = merge $machine_groups (dict $md_name $md_merged_values) }}
{{- end }}

{{- range $machine_group_name, $machine_group_values := $machine_groups }}
  {{- $label_matches := 0 }}
  {{- range $label_key, $label_value := $machine_group_values.capm3.hostSelector.matchLabels }}
    {{- if (eq (dig "bmh_metadata" "labels" $label_key "" $bmh_values) $label_value) }}
      {{- $label_matches = add1 $label_matches }}
    {{- end }}
  {{- end }}
  {{- if eq $label_matches (len $machine_group_values.capm3.hostSelector.matchLabels) }}
    {{- if gt (len $matching_machine_group_values) 0 }}
      {{ printf "[ERROR] Multiple cp/md have hostSelector matching baremetalhost '%s'" $bmh_name | fail }}
    {{- else }}
      {{- $matching_machine_group_values = $machine_group_values }}
      {{- $_ := set $matching_machine_group_values "machineGroupName" $machine_group_name }}
    {{- end }}
  {{- end }}
{{- end }}
{{ if not $matching_machine_group_values }}
  {{ printf "[ERROR] Unable to find cp/md definition for baremetalhost %s" $bmh_name | fail }}
{{- end }}
{{- $matching_machine_group_values | toJson -}}
{{- end }}


{{- /* This function translates network configuration to nmstate format.
It takes as parameter:
 - a machine deployment definition  (typically $envAll.Values.machine_deployments.xxxx)
  / or control_plane definition ( typically $envAll.Values.control_plane)
 - a bmh definition (typically $envAll.Values.baremetal_hosts.xxx)
 - a global capm3 configuration (typically $envAll.Values.capm3)
*/}}
{{- define "translateNetworkConfigToNmstate" -}}
{{- $machine_group := index . 0 -}}
{{- $bmh_values := index . 1 -}}
{{- $capm3_config := index . 2 -}}
interfaces:
{{- range $machine_network_interface_name, $machine_network_interface_values := $machine_group.network_interfaces }}
  {{- if eq $machine_network_interface_values.type "phy" }}
  {{- $_ := set $machine_network_interface_values "type" "ethernet" }}
  {{- end }}
- name: {{ $machine_network_interface_name }}
  type: {{ $machine_network_interface_values.type }}
{{/*
  {{- if eq $machine_network_interface_values.type "ethernet"  }}
    {{- if and (eq $machine_network_interface_name $machine_group.capm3.primary_pool_interface)
               (dig "ip_preallocations" "primary" "mac_address" "" $bmh_values) }}
  mac-address: {{ $bmh_values.ip_preallocations.primary.mac_address }}
    {{- end }}
    {{- if and (eq $machine_network_interface_name $machine_group.capm3.provisioning_pool_interface)
               (dig "ip_preallocations" "provisioning" "mac_address" "" $bmh_values) }}
  mac-address: {{ $bmh_values.ip_preallocations.provisioning.mac_address }}
    {{- end }}
  {{- end }}
  state: up
  mtu: {{ $capm3_config.network_interfaces.mtu }}
  {{- if eq $machine_network_interface_values.type "bond" }}
  link-aggregation:
    mode: {{ $machine_network_interface_values.bond_mode | default $capm3_config.network_interfaces.bond_mode }}
    port:
      {{- range $bond_interfaces := $machine_network_interface_values.interfaces }}
      - {{ $bond_interfaces }}
      {{- end }}
  {{- end }}
*/}}
  {{- if and (eq $machine_network_interface_name $machine_group.capm3.provisioning_pool_interface)
             (dig "ip_preallocations" "provisioning" "ip" "" $bmh_values) }}
  ipv4:
    address:
      - ip: {{ $bmh_values.ip_preallocations.provisioning.ip }}
        prefix-length: {{ $capm3_config.provisioning_pool_prefix }}
    enabled: true
    dhcp: false
    auto-dns: false
  {{- else if and (eq $machine_network_interface_name $machine_group.capm3.primary_pool_interface)
                (dig "ip_preallocations" "primary" "ip" "" $bmh_values) }}
  ipv4:
    address:
      - ip: {{ $bmh_values.ip_preallocations.primary.ip }}
        prefix-length: {{ $capm3_config.primary_pool_prefix }}
    enabled: true
    dhcp: false
    auto-dns: false
  {{- end }}
  {{- if hasKey $machine_network_interface_values "vlans" }}
    {{- range $vlan := $machine_network_interface_values.vlans }}
    {{- $machine_network_interface_vlan_name := printf "%s.%s" $machine_network_interface_name ($vlan.id | toString) }}
- name: {{ $machine_network_interface_vlan_name }}
  type: vlan
  state: up
  vlan:
    base-iface: {{ $machine_network_interface_name }}
    id: {{ $vlan.id }}
    protocol: 802.1q
      {{- if or (eq $machine_network_interface_vlan_name $machine_group.capm3.provisioning_pool_interface)
          (eq $machine_network_interface_vlan_name $machine_group.capm3.primary_pool_interface) }}
  ipv4:
    address:
        {{- if eq $machine_network_interface_vlan_name $machine_group.capm3.provisioning_pool_interface }}
      - ip: {{ $bmh_values.ip_preallocations.provisioning.ip }}
        prefix-length: {{ $capm3_config.provisioning_pool_prefix }}
        {{- else }}
      - ip: {{ $bmh_values.ip_preallocations.primary.ip }}
        prefix-length: {{ $capm3_config.primary_pool_prefix }}
        {{- end }}
    enabled: true
    dhcp: false
    auto-dns: false
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
dns-resolver:
  config:
    server: {{ $capm3_config.dns_servers | toYaml | nindent 10 }}
    {{- if or $capm3_config.networkData.primary_pool_interface $machine_group.capm3.networkData.primary_pool_interface $capm3_config.networkData.provisioning_pool_interface $machine_group.capm3.networkData.provisioning_pool_interface }}
routes:
  config:
      {{- $primary_interface_routes := deepCopy ($capm3_config.networkData.primary_pool_interface | default dict) -}}
      {{- tuple $primary_interface_routes $machine_group.capm3.networkData.primary_pool_interface | include "merge-append" }}
      {{- range $primary_route := $primary_interface_routes.routes }}
        {{- if hasKey $primary_route.gateway "fromIPPool" }}
          {{- fail (printf "'.gateway.fromIPPool' usage in \n%s\n\nis incompatible with 'baremetal_hosts.%s.ip_preallocations' usage. Please use '.gateway.string' to define route's next-hop" ($primary_interface_routes | toYaml) $bmh_values.name) -}}
        {{- else }}
    - destination: {{ printf "%s/%s" $primary_route.network ($primary_route.prefix | toString) }}
      next-hop-address: {{ $primary_route.gateway.string }}
      next-hop-interface: {{ $machine_group.capm3.primary_pool_interface }}
        {{- end }}
      {{- end }}
      {{- $provisioning_interface_routes := deepCopy ($capm3_config.networkData.provisioning_pool_interface | default dict) -}}
      {{- tuple $provisioning_interface_routes $machine_group.capm3.networkData.provisioning_pool_interface | include "merge-append" }}
      {{- range $provisioning_route := $provisioning_interface_routes.routes }}
        {{- if hasKey $provisioning_route.gateway "fromIPPool" }}
          {{- fail (printf "'.gateway.fromIPPool' usage in \n%s\n\nis incompatible with 'baremetal_hosts.%s.ip_preallocations' usage. Please use '.gateway.string' to define route's next-hop" ($provisioning_interface_routes | toYaml) $bmh_values.name) -}}
        {{- else }}
    - destination: {{ printf "%s/%s" $provisioning_route.network ($provisioning_route.prefix | toString) }}
      next-hop-address: {{ $provisioning_route.gateway.string }}
      next-hop-interface: {{ $machine_group.capm3.provisioning_pool_interface }}
        {{- end }}
      {{- end }}
    {{- else }}
routes:
  config:
    - destination: 0.0.0.0/0
      next-hop-address: '{{ $capm3_config.primary_pool_gateway }}'
      next-hop-interface: {{ $machine_group.capm3.primary_pool_interface }}
    {{- end }}
{{- end }}

{{- define "getNMstateConfigInterfaces" -}}
{{- $machine_group := index . 0 -}}
{{- $bmh_values := index . 1 -}}
{{- $capm3_config := index . 2 -}}
{{- range $interface_name, $interface_values := $machine_group.network_interfaces }}
  {{- if eq $interface_values.type "ethernet" -}}
- name: {{ $interface_name }}
    {{- if and (eq $interface_name $machine_group.capm3.primary_pool_interface)
               (dig "ip_preallocations" "primary" "mac_address" "" $bmh_values) }}
  macAddress: {{ $bmh_values.ip_preallocations.primary.mac_address }}
    {{- end }}
    {{- if and (eq $interface_name $machine_group.capm3.provisioning_pool_interface)
               (dig "ip_preallocations" "provisioning" "mac_address" "" $bmh_values) }}
  macAddress: {{ $bmh_values.ip_preallocations.provisioning.mac_address }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end }}


{{- /* This function returns a 'true'/'false' whether NMStateConfig should be used - return 'true' if every bmh has ip_preallocations
It takes as parameter:
 - complete cluster definition (typically $envAll)
It will fail if:
 - some bmh has ip_preallocations and some does not
*/}}
{{- define "useNMStateConfig" }}
{{- $envAll := index . 0 -}}
{{- $num_ip_preallocations := 0 -}}
{{- $bmh_count := 0 -}}
{{- $result := "" -}}
{{- range $bmh_name, $bmh_data := $envAll.Values.baremetal_hosts }}
  {{- $bmh_count = add $bmh_count 1 -}}
  {{- if and (hasKey $bmh_data "ip_preallocations") (ne (dig "ip_preallocations" "primary" "ip" "" $bmh_data) "") -}}
    {{- $num_ip_preallocations = add $num_ip_preallocations 1 -}}
  {{- end -}}
{{- end }}
{{- if gt $num_ip_preallocations 0 -}}
  {{- if eq $bmh_count $num_ip_preallocations -}}
    {{- $result = "true" -}}
  {{- else -}}
    {{- printf "[ERROR]: some bmh has ip_preallocations defined while some does not!" | fail -}}
  {{- end -}}
{{- else -}}
  {{- $result = "false" -}}
{{- end -}}
{{ $result }}
{{- end }}
