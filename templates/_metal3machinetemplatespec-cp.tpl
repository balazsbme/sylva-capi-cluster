{{ define "Metal3MachineTemplateSpec-CP" }}
# https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/examples/machinedeployment/machinedeployment.yaml
dataTemplate:
  name: {{ .Values.name }}-cp-metadata-{{ include "Metal3DataTemplateSpec-CP" . | sha1sum | trunc 10 }}
hostSelector:
  matchLabels:
    cluster-role: control-plane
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
  ipAddressesFromIPPool:
  - key: provisioningIP
    name: {{ .Values.metal3.provisioning_pool_name }}
  objectNames:
  - key: name
    object: machine
  - key: local-hostname
    object: machine
  - key: local_hostname
    object: machine
  prefixesFromIPPool:
  - key: provisioningCIDR
    name: {{ .Values.metal3.provisioning_pool_name }}
networkData:
  links:
    ethernets:
    - id: ens1f0
      macAddress:
        fromHostInterface: ens1f0
      type: phy
    - id: ens1f1
      macAddress:
        fromHostInterface: ens1f1
      type: phy
    bonds:
    - id: bond0
      bondLinks:
        - ens1f0
        - ens1f1
      bondMode: 802.3ad
      macAddress:
        fromHostInterface: ens1f0
    vlans:
    - id: bond0.13
      vlanID: 13
      vlanLink: bond0
      macAddress:
        fromHostInterface: ens1f0
  networks:
    ipv4:
    - id: bond0
      ipAddressFromIPPool: {{ .Values.metal3.provisioning_pool_name }}
      link: bond0
      routes:
      - gateway:
          fromIPPool: {{ .Values.metal3.provisioning_pool_name }}
        network: {{ .Values.metal3.provisioning_pool_network }}
        prefix: {{ .Values.metal3.provisioning_pool_prefix }}
    - id: bond0.13
      ipAddressFromIPPool: {{ .Values.metal3.public_pool_name }}
      link: bond0.13
      routes:
      - gateway:
          fromIPPool: {{ .Values.metal3.public_pool_name }}
        network: 0.0.0.0
  services:
    dns:
    - {{ .Values.metal3.dns_server }}
{{ end }}
