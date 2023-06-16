{{/*
abstract: |
  Returns a dict having as keys all the bonds used by machine_deployments.X.network_interfaces, like:
    bond0:
      bond_mode: 802.3ad
      first_phy_interface: ens1f0
    bond10:
      bond_mode: 802.3ad
      first_phy_interface: ens10f0

values: |
  tuple $ $machine_network_interfaces | include "dictOfBonds"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          ens1f0:
            bond_mode: 802.3ad
            bond: bond0
          ens1f1:
            bond_mode: 802.3ad
            bond: bond0
          ens10f0:
            bond_mode: 802.3ad
            bond: bond10
          ens10f1:
            bond_mode: 802.3ad
            bond: bond10

  Inside Metal3DataTemplateSpec-MD named template:
    bonds:
    {{ range $machine_network_interface_bond_name, $machine_network_interface_bond_def := fromYaml (tuple $ $machine_network_interfaces | include "dictOfBonds") }}
    - id: {{ $machine_network_interface_bond_name }}
    {{ end }}

return: |
  Dict with all bonds as keys iterated:
    bonds:
    - id: bond0
    - id: bond10
*/}}
{{- define "dictOfBonds" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond_dict := dict -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{/* we save the bond_mode for bond X from the first interface found to have bond X set */}}
    {{- $machine_network_interface_bond := dig "bond" "no_bond" $machine_network_interface_def -}}
    {{- if not (hasKey $machine_network_interface_bond_dict $machine_network_interface_bond) -}}
      {{- $_ := set $machine_network_interface_bond_dict $machine_network_interface_bond (dict "bond_mode" (dig "bond_mode" "no_bond_mode" $machine_network_interface_def)) -}}
      {{- $machine_network_interface_bond_dict := mergeOverwrite $machine_network_interface_bond_dict (dict $machine_network_interface_bond (dict "first_phy_interface" $machine_network_interface_name)) -}}
    {{- end -}}
{{- end -}}
{{- $machine_network_interface_bond_dict | toYaml -}}
{{- end -}}

{{/*
abstract: |
  Returns a list of all interfaces that are part of same bond

values: |
  tuple $ $machine_network_interfaces $machine_network_interface_bond_name | include "listOfInterfacesPerBond"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          ens1f0:
            bond_mode: 802.3ad
            bond: bond0
          ens1f1:
            bond_mode: 802.3ad
            bond: bond0

  Inside Metal3DataTemplateSpec-MD named template:
    bondLinks:
      {{ range $machine_network_interface_per_bond := (tuple $ $machine_network_interfaces "bond0" | include "listOfInterfacesPerBond"  | split ",") }}
      - {{ $machine_network_interface_per_bond }}
      {{ end }}

return: |
  List items for all interfaces using a specific bond:
    bondLinks:
      - ens1f0
      - ens1f1
*/}}
{{- define "listOfInterfacesPerBond" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond := index . 2 -}}
{{- $machine_network_interface_list := list -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{/* check if interface's bond is for the one of interest and save interface name in list of bond physical components if so */}}
    {{- if eq (dig "bond" "no_bond" $machine_network_interface_def) $machine_network_interface_bond -}}
        {{- $machine_network_interface_list = append $machine_network_interface_list $machine_network_interface_name -}}
    {{- end -}}
{{- end -}}
{{ join "," $machine_network_interface_list }}
{{- end -}}

{{/*
Return a list of all VLAN IDs that are configured on same bond
-- Currently not working

{{- define "listOfVlansPerBond" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond := index . 2 -}}
{{- $machine_network_interface_vlan_list := list -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{- range $machine_network_interface_per_bond := (tuple $ $machine_network_interfaces $machine_network_interface_bond | include "listOfInterfacesPerBond"  | split ",") -}}
        {{- if eq $machine_network_interface_name $machine_network_interface_per_bond -}}
            {{- range $machine_network_interface_vlan := (dig "id" "no_id" (dig "vlans" "no_vlans" $machine_network_interface_def | fromJson)) -}}
                {{- if not (hasKey $machine_network_interface_vlan_list $machine_network_interface_vlan) -}}
                    {{- $machine_network_interface_vlan_list = append $machine_network_interface_vlan_list $machine_network_interface_vlan -}}
                {{- end -}}
            {{- end -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{ join "," $machine_network_interface_vlan_list }}
{{- end -}}
*/}}
