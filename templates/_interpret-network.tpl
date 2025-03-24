{{/*
Return a list of all VLANs that are configured on same bond

values: |
  tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerBond"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          bond0:
            bond_mode: 802.3ad
            interfaces:
              - ens1f0
              - ens1f1
            vlans:
              - id: 92
          bond1:
            bond_mode: 802.3ad
            interfaces:
              - ens2f0
              - ens2f1
            vlans:
              - id: 206

  Inside Metal3DataTemplateSpec-MD named template:
    vlans:
    {{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
    {{- if hasKey $machine_network_interface_def "bond_mode" }}
{{ tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerBond" | indent 4}}
    {{- else }}
{{ tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerInterface" | indent 4}}
    {{- end }}
    {{- end }}

return: |
  networkData:
    links:
      vlans:
      - id: bond0.92
        vlanID: 92
        vlanLink: bond0
        macAddress:
          fromAnnotation:
            object: baremetalhost
            annotation: interface-mac.sylva.org/ens2f0
      - id: bond1.206
        vlanID: 206
        vlanLink: bond1
        macAddress:
          fromAnnotation:
            object: baremetalhost
            annotation: interface-mac.sylva.org/ens2f0
*/}}


{{- define "listOfVlansPerBond" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interface_name := index . 1 -}}
{{- $machine_network_interface_def  := index . 2 -}}
{{- $machine_network_interfaces     := index . 3 -}}
{{- $machine_networks               := index . 4 -}}
{{- $machine_bond_vlan_list := list -}}
{{- if hasKey $machine_network_interface_def "vlans" }}
  {{- range $vlan := $machine_network_interface_def.vlans }}
     {{- $vlan_id := cat $machine_network_interface_name "." $vlan.id | nospace | toYaml }}
     {{- $machine_bond_vlan_dict := dict "id" $vlan_id  -}}
     {{- $_ := set $machine_bond_vlan_dict "vlanID" $vlan.id -}}
     {{- $_ := set $machine_bond_vlan_dict "vlanLink" $machine_network_interface_name -}}
     {{- $_ := set $machine_bond_vlan_dict "mtu" 
         (tuple $envAll $vlan_id (omit $machine_network_interface_def "type") $machine_network_interfaces $machine_networks | include "calculate-mtu" | int) -}}
     {{- $_ := set $machine_bond_vlan_dict "macAddress" (dict "fromAnnotation" (
            dict "object" "baremetalhost"
                 "annotation" (printf "interface-mac.sylva.org/%s" (first $machine_network_interface_def.interfaces))
      )) -}}
     {{- $machine_bond_vlan_list = append $machine_bond_vlan_list $machine_bond_vlan_dict -}}
  {{- end -}}
{{- end -}}
{{- if not (empty $machine_bond_vlan_list) -}}
{{- $machine_bond_vlan_list | toYaml }}
{{- end -}}
{{- end -}}

{{/*
Return a list of all VLANs that are configured on same interface

values: |
  tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerInterface"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          ens1f0:
            vlans:
              - id: 92
          ens1f1:
            vlans:
              - id: 92

  Inside Metal3DataTemplateSpec-MD named template:
    vlans:
    {{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
    {{- if hasKey $machine_network_interface_def "bond_mode" }}
{{ tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerBond" | indent 4}}
    {{- else }}
{{ tuple $ $machine_network_interface_name $machine_network_interface_def | include "listOfVlansPerInterface" | indent 4}}
    {{- end }}
    {{- end }}

return: |
  networkData:
    links:
      vlans:
      - id: ens1f0.92
        vlanID: 92
        vlanLink: ens1f0
        macAddress:
          fromAnnotation:
            object: baremetalhost
            annotation: interface-mac.sylva.org/ens1f0
      - id: ens1f1.92
        vlanID: 92
        vlanLink: ens1f1
        macAddress:
          fromAnnotation:
            object: baremetalhost
            annotation: interface-mac.sylva.org/ens1f1
*/}}

{{- define "listOfVlansPerInterface" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interface_name := index . 1 -}}
{{- $machine_network_interface_def  := index . 2 -}}
{{- $machine_network_interfaces     := index . 3 -}}
{{- $machine_networks               := index . 4 -}}
{{- $machine_interface_vlan_list := list -}}
{{- if hasKey $machine_network_interface_def "vlans" }}
  {{- range $vlan := $machine_network_interface_def.vlans }}
     {{- $vlan_id := cat $machine_network_interface_name "." $vlan.id | nospace | toYaml }}
     {{- $machine_interface_vlan_dict := dict "id" $vlan_id  -}}
     {{- $_ := set $machine_interface_vlan_dict "vlanID" $vlan.id -}}
     {{- $_ := set $machine_interface_vlan_dict "vlanLink" $machine_network_interface_name -}}
     {{- $_ := set $machine_interface_vlan_dict "mtu" 
         (tuple $envAll $vlan_id (omit $machine_network_interface_def "type") $machine_network_interfaces $machine_networks | include "calculate-mtu" | int) -}}
     {{- $_ := set $machine_interface_vlan_dict "macAddress" ( dict "fromAnnotation" (
            dict "object" "baremetalhost"
                 "annotation" (printf "interface-mac.sylva.org/%s" $machine_network_interface_name)
      )) -}}
     {{- $machine_interface_vlan_list = append $machine_interface_vlan_list $machine_interface_vlan_dict -}}
  {{- end -}}
{{- end -}}
{{- if not (empty $machine_interface_vlan_list) -}}
{{- $machine_interface_vlan_list | toYaml }}
{{- end -}}
{{- end -}}


{{/*
capm3 default interface mappings

retrieve all the physical interface names from various network_interfaces definitions
and appends them to baremetal hosts interface mappings if they are not defined

this named template _modifies_ it's second parameters, which will contains the resulting list 

*/}}

{{- define "add-bmh-default-interface-mappings" -}}
  {{- $envAll := index . 0 -}}
  {{- $ifMappings := index . 1 -}}
  {{- tuple $ifMappings $envAll.Values.camp3 | include "append-network-interface-mappings" -}}
  {{- tuple $ifMappings $envAll.Values.control_plane | include "append-network-interface-mappings" -}}
  {{- tuple $ifMappings $envAll.Values.machine_deployment_default | include "append-network-interface-mappings" -}}
  {{- range $md_name, $md_def := $envAll.Values.machine_deployments -}}
    {{- tuple $ifMappings $md_def | include "append-network-interface-mappings" -}}
  {{- end -}}
{{- end -}}

{{/*
helper for capm3 default interface mappings

appends default interface mappings from network_interfaces definitions to provided dict

this named template _modifies_ it's first parameters, which will contains the resulting list 

*/}}

{{- define "append-network-interface-mappings" -}}
  {{- $ifMappings := index . 0 -}}
  {{- $network_interfaces_def := dig "network_interfaces" dict (index . 1 | default dict) -}}
  {{- range $interface_name, $interface_def := $network_interfaces_def }}
    {{- if and (eq $interface_def.type "phy") (not (hasKey $ifMappings $interface_name)) }}
      {{- $_ := set  $ifMappings $interface_name (dict "inspection_name" $interface_name) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}

{{/* Convert gateway from internal gateway representation (plain ipv4 as a string) to Metal3DataTemplate.spec.networkData.networks.ipv4.routes.gateway compatible format */}}
{{- define "routes-expand-gateway" -}}
  {{- $routes := index . 0 -}}
  {{- $updated_routes := list -}}
  {{- range $route := $routes -}}
    {{- if kindIs "string" $route.gateway -}}
      {{- $_ := set $route "gateway" (dict "string" $route.gateway) -}}
    {{- end -}}
    {{- $updated_routes = append $updated_routes $route -}}
  {{- end -}}
{{ $updated_routes | toYaml }}
{{- end -}}
  
{{/* Calculate interface mtu from different levels */}}
{{- define "calculate-mtu" -}}
  {{- $envAll := index . 0 -}}
  {{- $interface_name := index . 1 -}}
  {{- $interface_def := index . 2 -}}
  {{- $networks := index . 3 -}}
  {{- $interfaces := index . 4 -}}
  {{- $interface_mtu := $envAll.Values.capm3.default_network_settings.mtu -}}
  {{- $parent_mtu := "" -}}
  
  {{- range $network_name, $network_def := $networks -}}    
    {{- if eq $interface_name $network_def.interface -}}
       {{- $interface_mtu = pluck "mtu" $envAll.Values.capm3.default_network_settings $network_def $interface_def | last -}}
    {{- end -}}
  {{- end -}}

  {{/* If the interface is part of a bond set the mtu to the bond mtu */}}
  {{- if eq $interface_def.type "phy" -}}
    {{- range $other_iface_name, $other_iface_def := $interfaces -}}
      {{- if and (eq $other_iface_def.type "bond") ($other_iface_def.interfaces | has $interface_name) -}}
        {{- $interface_mtu = tuple $envAll $other_iface_name $other_iface_def $networks $interfaces | include "calculate-mtu" -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}

  {{/* If the interface has vlans attached adjust to the maximum mtu of the vlans */}}
  {{- if hasKey $interface_def "vlans" -}}
  {{- $vlan_mtu := 0 -}}
    {{- range $vlan := $interface_def.vlans -}}
      {{- $vlan_name := printf "%s.%s" $interface_name ($vlan.id | toString) -}}
      {{- $vlan_mtu = tuple $envAll $vlan_name (omit $interface_def "vlans" "mtu") $networks $interfaces | include "calculate-mtu" -}}
      {{- $interface_mtu = max $interface_mtu $vlan_mtu -}}
    {{- end -}}
  {{- end -}}

{{ $interface_mtu }}
{{- end -}}

{{/* Validate network definitions that cannot be validated by the schema */}}
{{- define "validate-networks" -}}
  {{- $envAll := index . 0 -}}
  {{- $networks := index . 1 -}}
  {{- range $network_name, $network_def := $networks -}}
    {{- if not (hasKey $envAll.Values.capm3.networks $network_name) -}}
      {{ printf "Network '%s' is not defined under Values.capm3.networks!" $network_name | fail }}
    {{- end -}}
  {{- end -}}
{{- end -}}

{{/* Generate networks definitions for metal3machineTemplate */}}
{{- define "get-networks-definitions" -}}
  {{- $envAll := index . 0 -}}
  {{- $networks := index . 1 -}}
  {{- tuple $networks | include "validate-network-interfaces" -}}
  {{- range $network_name, $network_def := $networks -}} 
    {{- if $network_def.interface }}
- id: {{ $network_def.interface }}
  ipAddressFromIPPool: {{ printf "%s-%s-pool" $envAll.Values.name $network_name }}
  link: {{ $network_def.interface }}
      {{- if or $network_def.routes $network_def.gateway }}
        {{- $routes := list }}
        {{- if $network_def.gateway }}
          {{- $routes = append ($network_def.routes | default list) (dict "gateway" (dict "fromIPPool" (printf "%s-%s-pool" $envAll.Values.name $network_name)) "network" "0.0.0.0") }}
        {{- else }}
          {{- $routes = $network_def.routes }}
        {{- end }}
  routes: {{ tuple $routes | include "routes-expand-gateway" | nindent 4 }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end -}}

{{/* Validate network interfaces for duplicates */}}
{{- define "validate-network-interfaces" -}}
  {{- $networks := index . 0 -}}
  {{- $interface_list := list -}}
  {{- range $network_name, $network_def := $networks -}}
    {{- if $network_def.interface -}}
      {{- if has $network_def.interface $interface_list -}}
        {{- printf "Network validation failed: interface %s is set for multiple networks" $network_def.interface | fail -}}
      {{- else -}}
        {{- $interface_list := append $interface_list $network_def.interface -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}

{{/* Validate a single gateway is defined */}}
{{- define "validate-gateway" -}}
  {{- $machine_group := index . 0 -}}
  {{- $bmh_name := index . 1 -}}
  {{- $has_gateway := false }}
  {{- range $network_name, $network_def := $machine_group.capm3.networks }}
    {{- if and $network_def.gateway $network_def.interface }}
      {{- if $has_gateway }}
        {{- printf "Multiple gateways resulted from the computation for machine group %s for baremetalHost %s. This is not supported." $machine_group.machineGroupName $bmh_name | fail }}
      {{- else }}
        {{- $has_gateway = true }}
      {{- end }}
    {{- end }}
    {{- if and $network_def.routes $network_def.interface }}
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
{{- end -}}
