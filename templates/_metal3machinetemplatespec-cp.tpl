{{ define "Metal3MachineTemplateSpec-CP" }}
nodeReuse: {{ pluck "nodeReuse" .Values.capm3 (.Values.control_plane.capm3 | default dict) | last }}
template:
  spec:
    dataTemplate:
      name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
    hostSelector: {{ .Values.control_plane.capm3.hostSelector | required "'hostSelector' needs to be defined under capm3 or control_plane.capm3" | toYaml | nindent 6 }}
    image: {{ include "capm3-image" (tuple . ".capm3/.control_plane.capm3" (mergeOverwrite (deepCopy .Values.capm3) (deepCopy .Values.control_plane.capm3))) | nindent 6 }}
{{ end }}

{{ define "Metal3DataTemplate-CP" }}
apiVersion: {{ include "getApiVersion" "Metal3DataTemplate" }}
kind: Metal3DataTemplate
metadata:
  name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  labels: {{ include "sylva-capi-cluster.labels" . | nindent 4 }}
  annotations:
    helm.sh/resource-policy: keep
spec:
# NOTE: the Metal3DataTemplate.spec fields .metaData & .networkData are immutable
# per https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/docs/api.md#updating-metadata-and-networkdata
{{ include "Metal3DataTemplateSpec-CP" . | indent 2 }}
{{ end }}

{{ define "Metal3DataTemplateSpec-CP" }}
{{- $networks := mergeOverwrite (deepCopy .Values.capm3.networks) (deepCopy (.Values.control_plane.capm3.networks | default dict)) }}
# https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/368
# TODO: try to templatize, get diff with https://github.com/metal3-io/cluster-api-provider-metal3/blob/6a9fe1d9e9fbea791094a709d5e79ad99c63b34b/examples/machinedeployment/machinedeployment.yaml#LL56C1-L136C18
clusterName: {{ .Values.name }}
  {{- if ne .Values.agent_config_format "ignition" }}
  {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
metaData:
  objectNames:
  - key: name
    object: baremetalhost
  - key: local-hostname
    object: baremetalhost
  - key: local_hostname
    object: baremetalhost
  {{- if .Values.enable_longhorn }}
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
    {{- range $interface_name, $interface_def := .Values.control_plane.network_interfaces }}
    {{- if not (eq $interface_def.type "bond") }}
    - id: {{ $interface_name }}
      mtu: {{ tuple $ $interface_name $interface_def $networks $.Values.control_plane.network_interfaces | include "calculate-mtu" }}
      macAddress:
        fromAnnotation:
          object: baremetalhost
          annotation: interface-mac.sylva.org/{{ $interface_name }}
      type: {{ dig "type" "phy" $interface_def  }}
    {{- end }}
    {{- end }}
    bonds:
    {{- range $interface_name, $interface_def := .Values.control_plane.network_interfaces }}
    {{- if eq $interface_def.type "bond" }}
    - id: {{ $interface_name }}
      mtu: {{ tuple $ $interface_name $interface_def $networks $.Values.control_plane.network_interfaces | include "calculate-mtu" }}
      bondLinks:
        {{- range $bond_interfaces := $interface_def.interfaces }}
        - {{ $bond_interfaces }}
        {{- end }}
      bondMode: {{ $interface_def.bond_mode | default $.Values.capm3.default_network_settings.bond_mode }}
      bondXmitHashPolicy: {{ $interface_def.bondXmitHashPolicy | default $.Values.capm3.default_network_settings.bondXmitHashPolicy }}
      macAddress:
        fromAnnotation:
          object: baremetalhost
          annotation: interface-mac.sylva.org/{{ first $interface_def.interfaces }}
    {{- end }}
    {{- end }}
    vlans:
    {{- range $interface_name, $interface_def := .Values.control_plane.network_interfaces }}
    {{- if eq $interface_def.type "bond" }}
{{ tuple $ $interface_name $interface_def $networks $.Values.control_plane.network_interfaces | include "listOfVlansPerBond" | indent 4 }}
    {{- else }}
{{ tuple $ $interface_name $interface_def $networks $.Values.control_plane.network_interfaces | include "listOfVlansPerInterface" | indent 4 }}
    {{- end }}
    {{- end }}
  networks:
    ipv4:
    {{- range $network_name, $network_def := $networks }}
    {{- if $network_def.interface }}
    - id: {{ $network_def.interface }}
      ipAddressFromIPPool: {{ printf "%s-%s-pool" $.Values.name $network_name }}
      link: {{ $network_def.interface }}
      {{- if or $network_def.routes $network_def.gateway }}
        {{- $routes := list }}
        {{- if $network_def.gateway }}
          {{- $routes = append ($network_def.routes | default list)
                               (dict "gateway" (dict "fromIPPool" (printf "%s-%s-pool" $.Values.name $network_name))
                                     "network" "0.0.0.0") }}
        {{- else }}
          {{- $routes = $network_def.routes }}
        {{- end }}
      routes: {{ tuple $routes | include "interpret-gateway" | nindent 8 }}
      {{- end }}
    {{- end }}
    {{- end }}
  services:
    dns: {{ .Values.capm3.dns_servers | toYaml | nindent 4 }}
  {{ end }} {{- /* if ne .Values.agent_config_format "ignition" */ -}}
{{ end }}
