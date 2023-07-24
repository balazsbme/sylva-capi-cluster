{{ define "Metal3MachineTemplateSpec-CP" }}
# https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/examples/machinedeployment/machinedeployment.yaml
dataTemplate:
  name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
hostSelector: {{ .Values.control_plane.infra.capm3.hostSelector | toYaml | nindent 2 }}
image:
  checksum: {{ .Values.metal3.machine_image_checksum }}
  checksumType: {{ .Values.metal3.machine_image_checksum_type }}
  format: {{ .Values.metal3.machine_image_format }}
  url: {{ .Values.metal3.machine_image_url }}
{{ end }}

{{ define "Metal3DataTemplate-CP" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1beta1
kind: Metal3DataTemplate
metadata:
  name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
spec:
# NOTE: the Metal3DataTemplate.spec fields .metaData & .networkData are immutable
# per https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/docs/api.md#updating-metadata-and-networkdata
{{ include "Metal3DataTemplateSpec-CP" . | indent 2 }}
{{ end }}

{{ define "Metal3DataTemplateSpec-CP" }}
# https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/368
# TODO: try to templatize, get diff with https://github.com/metal3-io/cluster-api-provider-metal3/blob/6a9fe1d9e9fbea791094a709d5e79ad99c63b34b/examples/machinedeployment/machinedeployment.yaml#LL56C1-L136C18
clusterName: {{ .Values.name }}
metaData:
  {{- if not .Values.metal3.dhcp_enable }}
  ipAddressesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ .Values.metal3.provisioning_pool_name }}
    key: provisioningIP
  {{- end }}
  objectNames:
  - key: name
    object: machine
  - key: local-hostname
    object: machine
  - key: local_hostname
    object: machine
  {{- if not .Values.metal3.dhcp_enable }}
  prefixesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ .Values.metal3.provisioning_pool_name }}
    key: provisioningCIDR
  {{- end }}
  {{- if .Values.enable_longhorn }}
  fromLabels:
  - key: longhorn
    object: baremetalhost
    label: longhorn
  fromAnnotations:
  - key: disk
    object: baremetalhost
    annotation: disk
  {{- end }}
networkData:
  links:
    ethernets:
    {{- range $interface_name, $interface_def := .Values.control_plane.infra.network_interfaces }}
    {{- if not (hasKey $interface_def "bond_mode") }}
    - id: {{ $interface_name }}
      macAddress:
        fromHostInterface: {{ $interface_name }}
      type: {{ dig "type" "phy" $interface_def  }}
    {{- end }}
    {{- end }}
    bonds:
    {{- range $interface_name, $interface_def := .Values.control_plane.infra.network_interfaces }}
    {{- if hasKey $interface_def "bond_mode" }}
    - id: {{ $interface_name }}
      bondLinks:
        {{- range $bond_interfaces := $interface_def.interfaces }}
        - {{ $bond_interfaces }}
        {{- end }}
      bondMode: {{ $interface_def.bond_mode }}
      macAddress: {}
    {{- end }}
    {{- end }}
    vlans:
    {{- range $interface_name, $interface_def := .Values.control_plane.infra.network_interfaces }}
    {{- if hasKey $interface_def "bond_mode" }}
{{ tuple $ $interface_name $interface_def | include "listOfVlansPerBond" | indent 4 }}
    {{- else }}
{{ tuple $ $interface_name $interface_def | include "listOfVlansPerInterface" | indent 4 }}
    {{- end }}
    {{- end }}
  networks:
    {{- if .Values.metal3.dhcp_enable }}
    ipv4DHCP:
    - id: {{ .Values.control_plane.infra.provisioning_pool_interface }}
      link: {{ .Values.control_plane.infra.provisioning_pool_interface }}
    - id: {{ .Values.control_plane.infra.public_pool_interface }}
      link: {{ .Values.control_plane.infra.public_pool_interface }}
    {{- else }}
    ipv4:
    - id: {{ .Values.control_plane.infra.provisioning_pool_interface }}
      ipAddressFromIPPool: {{ .Values.metal3.provisioning_pool_name }}
      link: {{ .Values.control_plane.infra.provisioning_pool_interface }}
      routes:
      - gateway:
          fromIPPool: {{ .Values.metal3.provisioning_pool_name }}
        network: {{ .Values.metal3.provisioning_pool_network }}
        prefix: {{ .Values.metal3.provisioning_pool_prefix }}
    - id: {{ .Values.control_plane.infra.public_pool_interface }}
      ipAddressFromIPPool: {{ .Values.metal3.public_pool_name }}
      link: {{ .Values.control_plane.infra.public_pool_interface }}
      routes:
      - gateway:
          fromIPPool: {{ .Values.metal3.public_pool_name }}
        network: 0.0.0.0
    {{- end }}
  services:
    dns:
    - {{ .Values.metal3.dns_server }}
{{ end }}
