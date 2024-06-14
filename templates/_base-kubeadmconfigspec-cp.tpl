{{- define "base-kubeadmConfigSpec-CP" }}

{{- $node_labels := dict "node-labels" (join "," (deepCopy (tuple . "nodeLabels" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) | include "transform_dict_to_list" | fromYamlArray)) -}}
{{- $node_taints := concat .Values.control_plane.kubeadm.nodeRegistration.taints (tuple (tuple . "nodeTaints" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) | include "format_taints_kubeadm" | fromYamlArray) -}}
{{- $node_annotations := deepCopy (tuple . "nodeAnnotations" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) }}

{{- $kubelet_config_file_options := tuple . "kubelet_config_file_options" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml }}
{{- $kubelet_extra_args := mergeOverwrite (deepCopy .Values.kubelet_extra_args | default dict) (deepCopy (tuple . "kubelet_extra_args" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) (deepCopy .Values.control_plane.kubelet_extra_args) -}}
{{- if $kubelet_config_file_options }}
{{- $kubelet_extra_args := mergeOverwrite $kubelet_extra_args (dict "config" "/etc/kubernetes/kubelet-configuration-file.yaml") -}}
{{- end }}
{{- $kubelet_extra_args := mergeOverwrite $kubelet_extra_args $node_labels -}}

initConfiguration:
  nodeRegistration:
{{- if not .Values.control_plane.kubeadm.default_taints }}
    taints: {{ $node_taints | toYaml | nindent 6 }}
{{- else -}}
{{- if $node_taints }}
    taints: {{ $node_taints | toYaml | nindent 6 }}
{{- end -}}
{{- end }}
    kubeletExtraArgs: {{ $kubelet_extra_args | toYaml | nindent 6 }}
joinConfiguration:
  nodeRegistration:
{{- if not .Values.control_plane.kubeadm.default_taints }}
    taints: {{ $node_taints | toYaml | nindent 6 }}
{{- else -}}
{{- if $node_taints }}
    taints: {{ $node_taints | toYaml | nindent 6 }}
{{- end -}}
{{- end }}
    kubeletExtraArgs: {{ $kubelet_extra_args | toYaml | nindent 6 }}
  {{- if .Values.etcd }}
clusterConfiguration:
  etcd:
    local:
      extraArgs:
      {{- range $key, $value := .Values.etcd }}
        {{ $key }}: {{ $value | quote }}
      {{ end -}}
  {{- else }}
clusterConfiguration: {}
  {{- end }}
ntp: {{ .Values.ntp | toYaml | nindent 2 }}
preKubeadmCommands:
  {{- if not (eq .Values.capi_providers.infra_provider "capd") }}
  - | {{ tuple . .Values.control_plane.node_class | include "get_node_class_grub_command" | nindent 4 }}
  {{- end }}
  {{- if and (not (eq .Values.capi_providers.infra_provider "capd")) .Values.use_custom_rancher_dns_resolver }}
  - | {{ include "shell-ubuntu-dns" . | nindent 4 }}
  {{- end }}
  - | {{- include "kubeadm-alias-commands" (tuple "cp") | nindent 2 }}
  - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
  - | {{ include "kernel-inotify-limits" . | nindent 4 }}
  - | {{ include "containerd-config.toml-registry-config" . | nindent 4 }}
files:
{{ $kubeadmcpfiles := list }}
{{- if $kubelet_config_file_options }}
{{- $kubeadmcpfiles = include "kubelet-config-file" (tuple . "kubelet_config_file_options" .Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) | append $kubeadmcpfiles -}}
{{- end }}
{{- if or (eq .Values.capi_providers.infra_provider "capo") (eq .Values.capi_providers.infra_provider "capv") (eq .Values.capi_providers.infra_provider "capm3") }}
    {{- $kubeadmcpfiles = include "kubernetes_kubeadm_vip" . | append $kubeadmcpfiles }}
{{- end }}
{{- if .Values.use_custom_rancher_dns_resolver }}
    {{- $kubeadmcpfiles = include "resolv_conf" . | append $kubeadmcpfiles -}}
{{- end }}
{{- if (.Values.registry_mirrors | dig "hosts_config" "") }}
    {{- $kubeadmcpfiles = include "registry_mirrors" . | append $kubeadmcpfiles  -}}
{{- end }}
{{- if .Values.proxies.http_proxy }}
    {{-  $kubeadmcpfiles = include "containerd_proxy_conf" . | append $kubeadmcpfiles -}}
{{- end }}
{{- $additional_files := mergeOverwrite (deepCopy .Values.additional_files) (deepCopy .Values.control_plane.additional_files) }}
{{- if $additional_files }}
    {{- $kubeadmcpfiles = tuple . $additional_files | include "additional_files" | append $kubeadmcpfiles -}}
{{- end }}
{{- if $kubeadmcpfiles -}}
  {{- range $kubeadmcpfiles -}}
    {{ . | indent 2 }}
  {{- end }}
{{- else }}
    []
{{- end }}
postKubeadmCommands:
  - set -e
{{- if $node_annotations -}}
  {{ range $node_annotation_key, $node_annotation_value := $node_annotations }}
  - kubectl --kubeconfig /etc/kubernetes/admin.conf annotate node $(hostname) {{ printf "%s=\"%s\"" $node_annotation_key $node_annotation_value }}
  {{- end -}}
{{- end }}
{{- if .Values.enable_longhorn }}
  - | {{ tuple .Values.capi_providers.infra_provider "cabpk" "cp" | include "shell-longhorn-node-metadata" | nindent 4 }}
{{- end }}
{{- end }}