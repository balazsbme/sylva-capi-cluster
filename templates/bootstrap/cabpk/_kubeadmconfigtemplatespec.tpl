{{- define "KubeadmConfigTemplateResource-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $machine_kubelet_extra_args := $machine_deployment_def.kubelet_extra_args -}}
  {{- $machine_kubeadm := $machine_deployment_def.kubeadm -}}
  {{- $machine_additional_commands := $machine_deployment_def.additional_commands -}}
  {{- $machine_additional_files := $machine_deployment_def.additional_files -}}
  {{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

  {{/*********** Initialize the components of the KubeadmConfigTemplate.spec.template.spec fields */}}
  {{- $base := tuple $envAll $machine_kubelet_extra_args $machine_additional_files $machine_infra_provider | include "base-KubeadmConfigTemplateSpec" | fromYaml }}
  {{- $infra := include (printf "%s-KubeadmConfigTemplateSpec" $machine_infra_provider) $envAll | fromYaml }}

spec:
  template:
    spec:
      joinConfiguration: {{ mergeOverwrite (deepCopy $base.joinConfiguration) $infra.joinConfiguration | toYaml | nindent 8 }}
      {{- if $envAll.Values.ntp }}
      ntp: {{ mergeOverwrite (deepCopy $base.ntp) $infra.ntp | toYaml | nindent 8 }}
      {{- end }}
      {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
      {{- if $machine_additional_commands }}
        {{- tuple $md_additional_commands $machine_additional_commands | include "merge-append" }}
      {{- end }}
        {{- $base_merged_infra := dict }}
        {{- tuple $base_merged_infra $base $infra | include "merge-append" }}
      preKubeadmCommands:
        {{ $base_merged_infra.preKubeadmCommands | toYaml | nindent 8 }}
      {{- if $md_additional_commands.pre_bootstrap_commands }}
        {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 8 }}
      {{- end }}
      files: {{ concat $base.files $infra.files | default list | toYaml | nindent 8 }}
      users: {{ mergeOverwrite (deepCopy ($envAll.Values.kubeadm | default dict)) $machine_kubeadm | dig "users" list | toYaml | nindent 8 }}
      postKubeadmCommands:
        {{ $base_merged_infra.postKubeadmCommands | toYaml | nindent 8 }}
      {{- if $md_additional_commands.post_bootstrap_commands }}
        {{ $md_additional_commands.post_bootstrap_commands | toYaml | nindent 8 }}
      {{- end }}
{{- end }}
