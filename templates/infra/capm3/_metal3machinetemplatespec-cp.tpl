{{ define "Metal3MachineTemplateResource-controlplane-hook" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

spec:
  nodeReuse: {{ pluck "nodeReuse" $envAll.Values.capm3 ($envAll.Values.control_plane.capm3 | default dict) | last }}
  template:
    spec:
      dataTemplate:
        name: {{ $envAll.Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
      hostSelector: {{ $envAll.Values.control_plane.capm3.hostSelector | required "'hostSelector' needs to be defined under capm3 or control_plane.capm3" | toYaml | nindent 8 }}
      image: {{ include "capm3-image" (tuple $envAll ".capm3/.control_plane.capm3" (mergeOverwrite (deepCopy $envAll.Values.capm3) (deepCopy $envAll.Values.control_plane.capm3))) | nindent 8 }}
{{ end }}

{{ define "Metal3DataTemplate-CP" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" "Metal3DataTemplate" }}
kind: Metal3DataTemplate
metadata:
  name: {{ $envAll.Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ $envAll.Release.Namespace }}
  labels: {{- include "sylva-capi-cluster.labels" $envAll | nindent 4 }}
  annotations:
    helm.sh/resource-policy: keep
spec:
# NOTE: the Metal3DataTemplate.spec fields .metaData & .networkData are immutable
# per https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/docs/api.md#updating-metadata-and-networkdata
{{ include "Metal3DataTemplateSpec-CP" . | indent 2 }}
{{ end }}

{{ define "Metal3DataTemplateSpec-CP" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

# https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/368
# TODO: try to templatize, get diff with https://github.com/metal3-io/cluster-api-provider-metal3/blob/6a9fe1d9e9fbea791094a709d5e79ad99c63b34b/examples/machinedeployment/machinedeployment.yaml#LL56C1-L136C18
clusterName: {{ $envAll.Values.name }}
  {{- if ne $envAll.Values.agent_config_format "ignition" }}
  {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
metaData:
  {{- if $envAll.Values.capm3.provisioning_pool_name }}
  ipAddressesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.capm3.provisioning_pool_name }}
    key: provisioningIP
  prefixesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.capm3.provisioning_pool_name }}
    key: provisioningCIDR
  {{- end }}
  objectNames:
  - key: name
    object: baremetalhost
  - key: local-hostname
    object: baremetalhost
  - key: local_hostname
    object: baremetalhost
  {{- if $envAll.Values.enable_longhorn }}
  fromLabels:
  - key: longhorn
    object: baremetalhost
    label: longhorn
  fromAnnotations:
  - key: sylva_longhorn_disks
    object: baremetalhost
    annotation: sylvaproject.org/default-longhorn-disks-config
  {{- end }}
networkData:
  links:
    ethernets:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if not (eq $interface_def.type "bond") }}
    - id: {{ $interface_name }}
      mtu: {{ $envAll.Values.capm3.network_interfaces.mtu }}
      macAddress:
        fromAnnotation:
          object: baremetalhost
          annotation: interface-mac.sylva.org/{{ $interface_name }}
      type: {{ dig "type" "phy" $interface_def  }}
    {{- end }}
    {{- end }}
    bonds:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if eq $interface_def.type "bond" }}
    - id: {{ $interface_name }}
      mtu: {{ $envAll.Values.capm3.network_interfaces.mtu }}
      bondLinks:
        {{- range $bond_interfaces := $interface_def.interfaces }}
        - {{ $bond_interfaces }}
        {{- end }}
      bondMode: {{ $interface_def.bond_mode | default $envAll.Values.capm3.network_interfaces.bond_mode }}
      bondXmitHashPolicy: {{ $interface_def.bondXmitHashPolicy | default $envAll.Values.capm3.network_interfaces.bondXmitHashPolicy }}
      macAddress:
        fromAnnotation:
          object: baremetalhost
          annotation: interface-mac.sylva.org/{{ first $interface_def.interfaces }}
    {{- end }}
    {{- end }}
    vlans:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if eq $interface_def.type "bond" }}
{{ tuple $envAll $interface_name $interface_def | include "listOfVlansPerBond" | indent 4 }}
    {{- else }}
{{ tuple $envAll $interface_name $interface_def | include "listOfVlansPerInterface" | indent 4 }}
    {{- end }}
    {{- end }}
  networks:
    ipv4:
    {{- if $envAll.Values.capm3.provisioning_pool_name }}
    - id: {{ $envAll.Values.control_plane.capm3.provisioning_pool_interface | default $envAll.Values.capm3.provisioning_pool_interface | required "provisioning_pool_interface needs to be specified under capm3 or control_plane.capm3" }}
      ipAddressFromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.capm3.provisioning_pool_name }}
      link: {{ $envAll.Values.control_plane.capm3.provisioning_pool_interface | default $envAll.Values.capm3.provisioning_pool_interface | required "provisioning_pool_interface needs to be specified under capm3 or control_plane.capm3" }}
      routes: {{ pluck "routes" ($envAll.Values.capm3.networkData.provisioning_pool_interface | default dict) ($envAll.Values.control_plane.capm3.networkData.provisioning_pool_interface | default dict) | last | default list | toYaml | nindent 8 }}
    {{- end }}
    - id: {{ $envAll.Values.control_plane.capm3.primary_pool_interface | default $envAll.Values.capm3.primary_pool_interface | required "primary_pool_interface needs to be specified under capm3 or control_plane.capm3" }}
      ipAddressFromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.capm3.primary_pool_name }}
      link: {{ $envAll.Values.control_plane.capm3.primary_pool_interface | default $envAll.Values.capm3.primary_pool_interface | required "primary_pool_interface needs to be specified under capm3 or control_plane.capm3" }}
      {{- if or $envAll.Values.capm3.networkData.primary_pool_interface $envAll.Values.control_plane.capm3.networkData.primary_pool_interface }}
      routes:
{{ pluck "routes" $envAll.Values.capm3.networkData.primary_pool_interface $envAll.Values.control_plane.capm3.networkData.primary_pool_interface | last | toYaml | indent 8 }}
      {{- else }}
      routes:
        - gateway:
            fromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.capm3.primary_pool_name }}
          network: 0.0.0.0
      {{- end }}
  services:
    dns: {{ $envAll.Values.capm3.dns_servers | toYaml | nindent 4 }}
  {{ end }} {{- /* if ne $envAll.Values.agent_config_format "ignition" */ -}}
{{ end }}
