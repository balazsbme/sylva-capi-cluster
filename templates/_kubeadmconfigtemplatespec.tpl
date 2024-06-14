{{- define "KubeadmConfigTemplateSpec" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $machine_kubelet_extra_args := $machine_deployment_def.kubelet_extra_args -}}
  {{- $machine_kubeadm := $machine_deployment_def.kubeadm -}}
  {{- $machine_additional_commands := $machine_deployment_def.additional_commands -}}
  {{- $machine_additional_files := $machine_deployment_def.additional_files -}}
  {{- $machine_node_class := $machine_deployment_def.node_class -}}
  {{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

  {{/*********** Initialize the components of the KubeadmConfigTemplate.spec.template.spec fields */}}
  {{- $base := tuple $envAll $machine_deployment_def| include "base-KubeadmConfigTemplateSpec" | fromYaml }}
  {{- $infra := include (printf "%s-KubeadmConfigTemplateSpec" $machine_infra_provider) $envAll | fromYaml }}

  {{- $node_class_additional_commands := deepCopy (tuple $envAll "additional_commands" $machine_node_class | include "get_node_class_argument" | fromYaml) }}
  {{- $node_class_nodeAnnotations := deepCopy (tuple $envAll "nodeAnnotations" $machine_node_class | include "get_node_class_argument" | fromYaml) }}

joinConfiguration: {{ mergeOverwrite $base.joinConfiguration $infra.joinConfiguration | toYaml | nindent 2 }}
{{- if $envAll.Values.ntp }}
ntp: {{ mergeOverwrite (deepCopy $base.ntp) $infra.ntp | toYaml | nindent 2 }}
{{- end }}
{{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
{{- tuple $md_additional_commands $machine_additional_commands $node_class_additional_commands | include "merge-append" }}
  {{- $base_merged_infra := dict }}
  {{- tuple $base_merged_infra $base $infra | include "merge-append" }}
preKubeadmCommands:
  {{ $base_merged_infra.preKubeadmCommands | toYaml | nindent 2 }}
{{- if $md_additional_commands.pre_bootstrap_commands }}
  {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 2 }}
{{- end }}
files: {{ concat $base.files $infra.files | default list | toYaml | nindent 2 }}
users: {{ mergeOverwrite (deepCopy ($envAll.Values.kubeadm | default dict)) $machine_kubeadm | dig "users" list | toYaml | nindent 2 }}
  {{- $md_nodeAnnotations := $node_class_nodeAnnotations }}
postKubeadmCommands:
  {{ $base_merged_infra.postKubeadmCommands | toYaml | nindent 2 }}
{{- if $md_additional_commands.post_bootstrap_commands }}
  {{ $md_additional_commands.post_bootstrap_commands | toYaml | nindent 2 }}
{{- end }}
{{- if $md_nodeAnnotations -}}
  {{ range $node_annotation_key, $node_annotation_value := $md_nodeAnnotations }}
  - kubectl --kubeconfig /etc/kubernetes/kubelet.conf annotate node $(hostname) {{ printf "%s=\"%s\"" $node_annotation_key $node_annotation_value }}
  {{- end -}}
{{- end }}
{{- end }}