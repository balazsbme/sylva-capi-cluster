{{- define "ignitionNetworkDataSecrets" -}}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_def := index . 1 -}}
{{- $machine_network_interfaces := $machine_deployment_def.network_interfaces -}}
{{- range $bmh_name, $bmh_def := $envAll.Values.baremetal_hosts }}

  {{/*********** Check if the baremetal_host is assigned to this md */}}
  {{- $label_matches := 0 }}
    {{- $_ := set $bmh_def.bmh_metadata "labels" ( mergeOverwrite (deepCopy $envAll.Values.baremetal_host_default.bmh_metadata.labels) $bmh_def.bmh_metadata.labels ) }}
  {{- range $label_key, $label_value := $machine_deployment_def.capm3.hostSelector.matchLabels }}
    {{- if (and (hasKey $bmh_def.bmh_metadata.labels $label_key) (eq (dig "bmh_metadata" "labels" $label_key "" $bmh_def) $label_value) ) }}
    {{- $label_matches = add1 $label_matches }}
    {{- end }}
  {{- end }}
{{- if eq $label_matches (len $machine_deployment_def.capm3.hostSelector.matchLabels) }}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ printf "%s-%s-networkdata" $envAll.Values.name $bmh_name }}
  namespace: {{ $envAll.Release.Namespace }}
type: Opaque
stringData: 
  networkData: |
    interfaces:
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces }}
{{- if eq $machine_network_interface_def.type "phy" }}
{{- $_ := set $machine_network_interface_def "type" "ethernet" }}
{{- end }}
    - name: {{ $machine_network_interface_name }}
      type: {{ $machine_network_interface_def.type }}
{{- if eq $machine_network_interface_def.type "ethernet" }}
      mac-address: {{ dig "ethernets" $machine_network_interface_name "mac_address" "" $bmh_def }}
{{- end }}
      state: up
      mtu: {{ $envAll.Values.capm3.network_interfaces.mtu }}
{{- if eq $machine_network_interface_def.type "bond" }}
      link-aggregation:
        mode: {{ $machine_network_interface_def.bond_mode | default $envAll.Values.capm3.network_interfaces.bond_mode }}
        port:
        {{- range $bond_interfaces := $machine_network_interface_def.interfaces }}
        - {{ $bond_interfaces }}
        {{- end }}
{{- end }}
{{- if or (eq $machine_network_interface_name $machine_deployment_def.capm3.provisioning_pool_interface)
          (eq $machine_network_interface_name $machine_deployment_def.capm3.primary_pool_interface) }}
      ipv4:
        address:
        {{- if eq $machine_network_interface_name $machine_deployment_def.capm3.provisioning_pool_interface }}
          - ip: {{ $bmh_def.ip_preallocations.provisioning.ip }}
            prefix-length: {{ $bmh_def.ip_preallocations.provisioning.prefix }}
        {{- else }}
          - ip: {{ $bmh_def.ip_preallocations.primary.ip }}
            prefix-length: {{ $bmh_def.ip_preallocations.primary.prefix }}
        {{- end }}
        enabled: true
        dhcp: false
        auto-dns: false
{{- end }}
{{- if hasKey $machine_network_interface_def "vlans" }}
  {{- range $vlan := $machine_network_interface_def.vlans }}
  {{- $machine_network_interface_vlan_name := printf "%s.%s" $machine_network_interface_name ($vlan.id | toString) }}
    - name: {{ $machine_network_interface_vlan_name }}
      type: vlan
      state: up
      vlan:
        base-iface: {{ $machine_network_interface_name }}
        id: {{ $vlan.id }}
        protocol: 802.1q
    {{- if or (eq $machine_network_interface_vlan_name $machine_deployment_def.capm3.provisioning_pool_interface)
          (eq $machine_network_interface_vlan_name $machine_deployment_def.capm3.primary_pool_interface) }}
      ipv4:
        address:
        {{- if eq $machine_network_interface_vlan_name $machine_deployment_def.capm3.provisioning_pool_interface }}
          - ip: {{ $bmh_def.ip_preallocations.provisioning.ip }}
            prefix-length: {{ $bmh_def.ip_preallocations.provisioning.prefix }}
        {{- else }}
          - ip: {{ $bmh_def.ip_preallocations.primary.ip }}
            prefix-length: {{ $bmh_def.ip_preallocations.primary.prefix }}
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
        server: {{ $envAll.Values.capm3.dns_servers | toYaml | nindent 10 }}
    {{- if or $envAll.Values.capm3.networkData.primary_pool_interface $machine_deployment_def.capm3.networkData.primary_pool_interface }}
    routes:
      config:
      {{- range $route := (tuple $envAll.Values.capm3.networkData.primary_pool_interface $machine_deployment_def.capm3.networkData.primary_pool_interface | include "merge-append") }}
        - destination: {{ printf "%s/%s" $route.network $route.prefix }}
          next-hop-address: {{ $route.gateway.string }}
          next-hop-interface: {{ $machine_deployment_def.capm3.primary_pool_interface }}
      {{- end }}
    {{- else }}
    routes:
      config:
        - destination: 0.0.0.0/0
          next-hop-address: '{{ $envAll.Values.capm3.primary_pool_gateway }}'
          next-hop-interface: {{ $machine_deployment_def.capm3.primary_pool_interface }}
    {{- end }}
{{- end }}
{{- end }}
{{- end }}
