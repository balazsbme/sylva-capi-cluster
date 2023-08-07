{{ define "Metal3MachineTemplateSpec-CP" }}
# https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/examples/machinedeployment/machinedeployment.yaml
dataTemplate:
  name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
hostSelector: {{ .Values.control_plane.capm3.hostSelector | toYaml | nindent 2 }}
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
{{- $envAll := . -}}

  {{/*********** Get the BMC addresses for all baremetal_hosts in a list
  to create /32 routes for them from Metal3Machine */}}
  {{- $bmh_address_list := list -}}
  {{- range $bmh_name, $bmh_data := $envAll.Values.baremetal_hosts -}}
    {{/*********** Finalize the definition of the baremetal_host.X
    item by merging the baremetal_host_default */}}
    {{- $bmh_def := dict -}}
    {{- $bmh_def := deepCopy ($envAll.Values.baremetal_host_default | default dict) -}}
    {{- $bmh_def := mergeOverwrite $bmh_def $bmh_data -}}
    {{- $bmh_spec := $bmh_def.bmh_spec -}}
    {{- $bmh_address_list = append $bmh_address_list (splitn ":" 2 (splitn "/" 2 (splitn "//" 2 $bmh_spec.bmc.address)._1)._0)._0 -}}
  {{- end -}}

clusterName: {{ $envAll.Values.name }}
metaData:
  ipAddressesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.provisioning_pool_name }}
    key: provisioningIP
  objectNames:
  - key: name
    object: machine
  - key: local-hostname
    object: machine
  - key: local_hostname
    object: machine
  prefixesFromIPPool:
  - kind: IPPool
    apiGroup: ipam.metal3.io
    name: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.provisioning_pool_name }}
    key: provisioningCIDR
  {{- if $envAll.Values.enable_longhorn }}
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
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if not (hasKey $interface_def "bond_mode") }}
    - id: {{ $interface_name }}
      macAddress:
        fromHostInterface: {{ $interface_name }}
      type: {{ dig "type" "phy" $interface_def  }}
    {{- end }}
    {{- end }}
    bonds:
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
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
    {{- range $interface_name, $interface_def := $envAll.Values.control_plane.network_interfaces }}
    {{- if hasKey $interface_def "bond_mode" }}
{{ tuple $ $interface_name $interface_def | include "listOfVlansPerBond" | indent 4 }}
    {{- else }}
{{ tuple $ $interface_name $interface_def | include "listOfVlansPerInterface" | indent 4 }}
    {{- end }}
    {{- end }}
  networks:
    ipv4:
    - id: {{ $envAll.Values.control_plane.provisioning_pool_interface }}
      ipAddressFromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.provisioning_pool_name }}
      link: {{ $envAll.Values.control_plane.provisioning_pool_interface }}
      routes:
      {{- if not (empty $bmh_address_list) }}
        {{- range $bmh_address := $bmh_address_list }}
      - gateway:
          fromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.provisioning_pool_name }}
        network: {{ $bmh_address }}
        prefix: 32
        {{- end }}
      {{- else }}
        []
      {{- end }}
    - id: {{ $envAll.Values.control_plane.public_pool_interface }}
      ipAddressFromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.public_pool_name }}
      link: {{ $envAll.Values.control_plane.public_pool_interface }}
      routes:
      - gateway:
          fromIPPool: {{ printf "%s-%s" $envAll.Values.name $envAll.Values.metal3.public_pool_name }}
        network: 0.0.0.0
  services:
    dns:
    - {{ $envAll.Values.metal3.dns_server }}
{{ end }}
