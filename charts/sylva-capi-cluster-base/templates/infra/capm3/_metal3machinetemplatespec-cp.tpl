{{ define "Metal3MachineTemplate-resource-CP-overlay" }}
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
    {{- if $envAll.Values.secrets.hash }}
    sylvaproject.org/cluster-secrets-hash: {{ $envAll.Values.secrets.hash }}
    {{- end }}
spec:
# NOTE: the Metal3DataTemplate.spec fields .metaData & .networkData are immutable
# per https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/docs/api.md#updating-metadata-and-networkdata
{{ include "Metal3DataTemplateSpec-CP" . | indent 2 }}
{{ end }}

{{ define "Metal3DataTemplateSpec-CP" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_def := index . 1 -}}

{{- $networks := mergeOverwrite (deepCopy $envAll.Values.capm3.networks) (deepCopy ($envAll.Values.control_plane.capm3.networks | default dict)) }}

# https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/368
# TODO: try to templatize, get diff with https://github.com/metal3-io/cluster-api-provider-metal3/blob/6a9fe1d9e9fbea791094a709d5e79ad99c63b34b/examples/machinedeployment/machinedeployment.yaml#LL56C1-L136C18
clusterName: {{ $envAll.Values.name }}
metaData:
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
  {{- if ne $envAll.Values.agent_config_format "ignition" }}
  {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
networkData:
  links:
    ethernets:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if not (eq $interface_def.type "bond") }}
    - id: {{ $interface_name }}
      mtu: {{ tuple $envAll $interface_name $interface_def $networks $envAll.Values.control_plane.network_interfaces | include "calculate-mtu" }}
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
      mtu: {{ tuple $envAll $interface_name $interface_def $networks $envAll.Values.control_plane.network_interfaces | include "calculate-mtu" }}
      bondLinks:
        {{- range $bond_interfaces := $interface_def.interfaces }}
        - {{ $bond_interfaces }}
        {{- end }}
      bondMode: {{ $interface_def.bond_mode | default $envAll.Values.capm3.default_network_settings.bond_mode }}
      bondXmitHashPolicy: {{ $interface_def.bondXmitHashPolicy | default $envAll.Values.capm3.default_network_settings.bondXmitHashPolicy }}
      macAddress:
        fromAnnotation:
          object: baremetalhost
          annotation: interface-mac.sylva.org/{{ first $interface_def.interfaces }}
    {{- end }}
    {{- end }}
    vlans:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if eq $interface_def.type "bond" }}
{{ tuple $envAll $interface_name $interface_def $networks $envAll.Values.control_plane.network_interfaces | include "listOfVlansPerBond" | indent 4 }}
    {{- else }}
{{ tuple $envAll $interface_name $interface_def $networks $envAll.Values.control_plane.network_interfaces | include "listOfVlansPerInterface" | indent 4 }}
    {{- end }}
    {{- end }}
  {{- $networks := tuple $envAll $networks | include "get-networks-definitions" }}
  networks:
    ipv4: {{ $networks | nindent 6 }}
  services:
    dns: {{ $envAll.Values.capm3.dns_servers | toYaml | nindent 4 }}
  {{ end }} {{- /* if ne $envAll.Values.agent_config_format "ignition" */ -}}
{{ end }}
