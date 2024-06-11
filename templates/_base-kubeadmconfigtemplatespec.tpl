{{- define "base-KubeadmConfigTemplateSpec" }}
{{- $envAll := index . 0 -}}

{{- $machine_deployment_def := index . 1 -}}

{{- $machine_kubelet_extra_args := $machine_deployment_def.kubelet_extra_args -}}
{{- $machine_additional_files := $machine_deployment_def.additional_files -}}
{{- $machine_node_class := $machine_deployment_def.node_class -}}
{{- $machine_taints := $machine_deployment_def.nodeTaints -}}
{{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

{{- $node_labels := dict "node-labels" (join "," (deepCopy (tuple $envAll "nodeLabels" $machine_node_class | include "get_node_class_argument" | fromYaml) | include "transform_dict_to_list" | fromYamlArray)) -}}
{{- $node_taints := dict "register-with-taints" (join "," (deepCopy (tuple $envAll "nodeTaints" $machine_node_class | include "get_node_class_argument" | fromYaml) | include "transform_dict_to_list" | fromYamlArray)) -}}
{{- $kubelet_extra_args := mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (dict "config" "/etc/kubernetes/kubelet-configuration-file.yaml") (deepCopy (tuple $envAll "kubelet_extra_args" $machine_node_class | include "get_node_class_argument" | fromYaml)) $machine_kubelet_extra_args -}}
{{- $kubelet_extra_args := mergeOverwrite $kubelet_extra_args $node_labels $node_taints -}}

joinConfiguration:
  nodeRegistration:
    kubeletExtraArgs: {{ $kubelet_extra_args | toYaml | nindent 6 }}
ntp: {{ $envAll.Values.ntp | toYaml | nindent 2 }}
preKubeadmCommands:
  {{- if not (eq $machine_infra_provider "capd") }}
  - | {{ tuple $envAll $machine_node_class | include "get_node_class_grub_command" | nindent 4 }}
  {{- end }}
  {{- if and (not (eq $machine_infra_provider "capd")) $envAll.Values.use_custom_rancher_dns_resolver }}
  - | {{ include "shell-ubuntu-dns" $envAll | nindent 4 }}
  {{- end }}
  - | {{- include "kubeadm-alias-commands" (tuple "md") | nindent 2 }}
  - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
  - | {{ include "kernel-inotify-limits" $envAll | nindent 4 }}
  - | {{ include "containerd-config.toml-registry-config" $envAll | nindent 4 }}
files:
{{- $kubeadmctfiles := list -}}
{{- if $envAll.Values.use_custom_rancher_dns_resolver -}}
    {{- $kubeadmctfiles = include "resolv_conf" $envAll | append $kubeadmctfiles -}}
{{- end }}
{{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") -}}
    {{-  $kubeadmctfiles = include "registry_mirrors" $envAll | append $kubeadmctfiles -}}
{{- end }}
{{- if $envAll.Values.proxies.http_proxy }}
    {{-  $kubeadmctfiles = include "containerd_proxy_conf" $envAll | append $kubeadmctfiles -}}
{{- end }}
{{- $kubeadmctfiles = include "kubelet-config-file" (tuple $envAll "kubelet_config_file_options" $machine_node_class | include "get_node_class_argument" | fromYaml) | append $kubeadmctfiles -}}
{{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) $machine_additional_files }}
{{- if $additional_files }}
    {{- $kubeadmctfiles = tuple $envAll $additional_files | include "additional_files" | append $kubeadmctfiles -}}
{{- end }}
{{- if $kubeadmctfiles }}
    {{- range $kubeadmctfiles -}}
        {{ . | indent 2 }}
    {{- end }}
{{- else }}
        []
{{- end }}
postKubeadmCommands:
  - set -e
  {{- if $envAll.Values.enable_longhorn }}
  - | {{ tuple $machine_infra_provider "cabpk" "md" | include "shell-longhorn-node-metadata" | nindent 4 }}
  {{- end }}
{{- end }}
