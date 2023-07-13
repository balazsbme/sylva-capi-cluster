{{- define "capd-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs: []
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capo-RKE2ConfigTemplateSpec" }}
{{- $envAll := index . 0 }}
agentConfig:
  kubelet:
    extraArgs:
      - "provider-id=openstack:///{{`{{ ds.meta_data.uuid }}`}}"
  # TODO: confirm agentConfig.nodeName for CAPO
  # nodeName: {}
  {{- if $envAll.Values.enable_longhorn }}
  nodeLabels:
    - node.longhorn.io/create-default-disk=true
  {{- end }}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capv-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs: []
  nodeName: {{`"{{ ds.meta_data.hostname }}"`}}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/vmware/rke2configtemplate.yaml
files: []
{{- end }}

{{- define "capm3-RKE2ConfigTemplateSpec" }}
{{- $envAll := index . 0 }}
{{- $machine_rke2_additional_user_data := index . 1 -}}
{{- $node_additional_labels := index . 2 -}}
# {{- if $envAll.Values.enable_longhorn }}
{{- $node_additional_labels := concat ($node_additional_labels "node.longhorn.io/create-default-disk={{`{{ds.meta_data.longhorn}}`}}") }}
# {{- end }}

agentConfig:
{{- if $machine_rke2_additional_user_data }}
  additionalUserData: 
    config: |{{ mergeOverwrite (deepCopy $envAll.Values.default.rke2.additionalUserData) (deepCopy $envAll.Values.machine_deployment_default.rke2.additionalUserData) $machine_rke2_additional_user_data | toYaml | nindent 6 }}
{{- end }}
  kubelet:
    extraArgs:
      - provider-id=metal3://{{`{{ ds.meta_data.uuid }}`}}
  nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}
  {{- if $node_additional_labels }}
  nodeLabels: {{ $node_additional_labels | toYaml | nindent 4 }}
  {{- end }}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/metal3/sample-cluster.yaml
  - netplan apply
  {{- if $envAll.Values.enable_longhorn }}
  - mkfs.ext4 {{`"{{ds.meta_data.disk}}"`}}
  - mkdir -p /var/lib/longhorn
  - mount -t ext4 {{`"{{ds.meta_data.disk}}"`}} /var/lib/longhorn
  {{- end }}

files: []
{{- end }}
