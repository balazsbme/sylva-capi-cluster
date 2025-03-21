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
    {{- $md_merged_values := mergeOverwrite (deepCopy $envAll.Values.machine_deployment_default) $md_values }}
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
{{- $_ := set $matching_machine_group_values "capm3" (mergeOverwrite (deepCopy $envAll.Values.capm3) (deepCopy $matching_machine_group_values.capm3)) }}
{{- $matching_machine_group_values | toJson -}}
{{- end }}


{{- /* This function translates network configuration to nmstate format.
It takes as parameter:
 - a machine deployment definition  (typically $envAll.Values.machine_deployments.xxxx)
  / or control_plane definition ( typically $envAll.Values.control_plane)
 - the name of the baremetal host
 - a bmh definition (typically $envAll.Values.baremetal_hosts.xxx)
 - a global capm3 configuration (typically $envAll.Values.capm3)
*/}}
{{- define "translateNetworkConfigToNmstate" -}}
{{- $machine_group := index . 0 -}}
{{- $bmh_name := index . 1 -}}
{{- $bmh_values := index . 2 -}}
{{- $capm3_config := index . 3 -}}
{{- $capi_provider := index . 4 -}}

{{/* Validate only a single gateway is defined */}}
{{- $has_gateway := false }}
{{- range $network_name, $network_def := $machine_group.capm3.networks }}
  {{- if $network_def.gateway }}
    {{- if $has_gateway }}
      {{- printf "Multiple gateways resulted from the computation for machine group %s for baremetalHost %s. This is not supported." $machine_group.machineGroupName $bmh_name | fail }}
    {{- else }}
      {{- $has_gateway = true }}
    {{- end }}
  {{- end }}
  {{- if $network_def.routes }}
    {{- range $route := $network_def.routes }}
      {{- if eq $route.network "0.0.0.0" }}
        {{- if $has_gateway }}
          {{- printf "Multiple gateways resulted from the computation for machine group %s for baremetalHost %s. This is not supported." $machine_group.machineGroupName $bmh_name | fail }}
        {{- else }}
          {{- $has_gateway = true }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}

interfaces:
{{- range $machine_network_interface_name, $machine_network_interface_values := $machine_group.network_interfaces }}
  {{- /* If interface name was provided in interface_mappings, use it as identifier wherever we refer to physical interfaces */}}
  {{- $host_network_interface_name := dig "interface_mappings" $machine_network_interface_name "inspection_name" $machine_network_interface_name $bmh_values }}
  {{- /* Try matching the interface to a network and update corresponding values */}}
  {{- range $network_name, $network_def := $machine_group.capm3.networks }}
    {{- if eq $machine_network_interface_name $network_def.interface }}
      {{- if dig "ip_preallocations" $network_name "" $bmh_values }}
        {{- $_ := set $machine_network_interface_values "preallocated_ip" (index $bmh_values.ip_preallocations $network_name) }}
        {{- $_ := set $machine_network_interface_values "preallocated_prefix" (regexSplit "/" $network_def.subnet -1 | last) }}
      {{- end }}
    {{- end }}
  {{- end }}
  {{- $mtu := tuple (dict "Values" (dict "capm3" $capm3_config))
                    $machine_network_interface_name
                    $machine_network_interface_values
                    $machine_group.capm3.networks
                    $machine_group.network_interfaces | include "calculate-mtu" }}
  {{- if eq $machine_network_interface_values.type "phy" }}
    {{- $_ := set $machine_network_interface_values "type" "ethernet" }}
  {{- end }}
  - name: {{ $host_network_interface_name }}
    type: {{ $machine_network_interface_values.type }}
    state: up    
    mtu: {{ $mtu }}
  {{- $mac_address := dig "interface_mappings" $machine_network_interface_name "mac_address" false $bmh_values -}}
  {{- if and $mac_address (eq $machine_network_interface_values.type "ethernet") }}
    {{- /* If mac address was provided in interface_mappings, use it as identifier (see https://nmstate.io/features/mac_identifier.html) */}}
    {{- /* The following will cause issue for cabpoa */}}
    {{- if ne $capi_provider "cabpoa" }}
    identifier: mac-address
    mac-address: {{ $mac_address }}
    {{- end }}
  {{- end }}
  {{- if eq $machine_network_interface_values.type "bond" }}
    link-aggregation:
      mode: {{ $machine_network_interface_values.bond_mode | default $capm3_config.default_network_settings.bond_mode }}
      port:
      {{- range $bond_interface := $machine_network_interface_values.interfaces }}
      - {{ dig "interface_mappings" $bond_interface "name" $bond_interface $bmh_values }}
      {{- end }}
  {{- end }}
  {{- if $machine_network_interface_values.preallocated_ip }}
    ipv4:
      address:
        - ip: {{ $machine_network_interface_values.preallocated_ip }}
          prefix-length: {{ $machine_network_interface_values.preallocated_prefix }}
      enabled: true
      dhcp: false
      auto-dns: false
  {{- end }}
  {{- if hasKey $machine_network_interface_values "vlans" }}
    {{- range $vlan := $machine_network_interface_values.vlans }}
    {{- $machine_network_interface_vlan_name := printf "%s.%s" $host_network_interface_name ($vlan.id | toString) }}
  - name: {{ $machine_network_interface_vlan_name }}
    type: vlan
    state: up
    mtu: {{ $mtu }}
    vlan:
      base-iface: {{ $host_network_interface_name }}
      id: {{ $vlan.id }}
      protocol: 802.1q
      {{- range $network_name, $network_def := $machine_group.capm3.networks }}
      {{- if  and (eq $machine_network_interface_vlan_name $network_def.interface)
          (dig "ip_preallocations" $network_name "" $bmh_values) }}
    ipv4:
      address:
        - ip: {{ index $bmh_values.ip_preallocations $network_name }}
          prefix-length: {{ (regexSplit "/" $network_def.subnet -1 | last) }}
      enabled: true
      dhcp: false
      auto-dns: false
      {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
dns-resolver:
  config:
    server: {{ $capm3_config.dns_servers | toYaml | nindent 6 }}
routes:
  config:
  {{- range $network_name, $network_def := $machine_group.capm3.networks }}
    {{- if $network_def.interface }}
      {{- /* If interface name was provided in interface_mappings, use it as identifier wherever we refer to physical interfaces */}}
      {{- $host_network_interface_name := dig "interface_mappings" $network_def.interface "inspection_name" $network_def.interface $bmh_values }}
      {{- range $route := $network_def.routes }}
    - destination: {{ printf "%s/%d" $route.network (int $route.prefix) }}
      next-hop-address: {{ $route.gateway }}
      next-hop-interface: {{ $host_network_interface_name }}
      {{- end }}
      {{- if $network_def.gateway }}
    - destination: 0.0.0.0/0
      next-hop-address: {{ $network_def.gateway }}
      next-hop-interface: {{ $host_network_interface_name }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}

{{- define "getNMstateConfigInterfaces" -}}
{{- $machine_group := index . 0 -}}
{{- $bmh_name := index . 1 -}}
{{- $bmh_values := index . 2 -}}
{{- $capm3_config := index . 3 -}}
{{- $num_of_interfaces := 0 -}}
{{- range $interface_name, $interface_values := $machine_group.network_interfaces }}
  {{- if eq $interface_values.type "ethernet" -}}
    {{- $mac_address := dig "interface_mappings" $interface_name "mac_address" "" $bmh_values }}
    {{- if $mac_address }}
- name: {{ $interface_name }}
  macAddress: {{ $mac_address }}
      {{- $num_of_interfaces = (add $num_of_interfaces 1) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- if not $num_of_interfaces }}
  {{- fail (printf "[ERROR] interface_mappings.mac_address is missing under baremetal_host '%s'" $bmh_name) }}
{{- end }}
{{- end }}
