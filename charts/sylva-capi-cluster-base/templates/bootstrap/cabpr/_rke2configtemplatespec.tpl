{{- define "RKE2ConfigTemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $node_class_additional_commands := deepCopy (tuple $envAll "additional_commands" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}
  {{- $node_class_nodeAnnotations := deepCopy (tuple $envAll "nodeAnnotations" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}

  {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- tuple $md_additional_commands $machine_deployment_def.additional_commands $node_class_additional_commands| include "merge-append" }}

  {{- $reserved_system_cores := tuple $envAll "kernel_cmdline" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml | dig "reserved_system_cores" 0 -}}


spec:
  template:
    spec:
      agentConfig:
      {{- if $envAll.Values.cis_profile }}
        cisProfile: {{ $envAll.Values.cis_profile }}
      {{- end }}
        additionalUserData:
          config: |{{ mergeOverwrite (deepCopy $envAll.Values.rke2.additionalUserData.config) (deepCopy $machine_deployment_def.rke2.additionalUserData.config) | toYaml | nindent 12 }}
          strict: {{ pluck "strict" $envAll.Values.rke2.additionalUserData $machine_deployment_def.rke2.additionalUserData | last | default false | toYaml }}
        nodeLabels:
          {{  mergeOverwrite (deepCopy $envAll.Values.rke2.nodeLabels) (deepCopy ($machine_deployment_def.rke2.nodeLabels | default dict)) (deepCopy (tuple $envAll "nodeLabels" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 10 }}
        {{/*
        CABPR v0.2.0 RKE2ConfigTemplate.spec.template.spec.agentConfig.nodeAnnotations does not result in node annotations; see https://gitlab.com/sylva-projects/sylva-core/-/issues/417#note_1668330146
        nodeAnnotations: {{ mergeOverwrite (deepCopy $envAll.Values.rke2.nodeAnnotations) ($machine_deployment_def.rke2.nodeAnnotations | default dict) | toYaml | nindent 4 }}
        */}}
        airGapped: {{ $envAll.Values.air_gapped }}
        nodeTaints: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeTaints | default dict )) (deepCopy ($machine_deployment_def.nodeTaints | default dict)) (deepCopy (tuple $envAll "nodeTaints" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 10 }}
        kubelet:
          extraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (dict "config" "/var/lib/rancher/rke2/server/kubelet-configuration-file.yaml") (deepCopy $machine_deployment_def.kubelet_extra_args) (deepCopy (tuple $envAll "kubelet_extra_args" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | include "quote-dict-values" | nindent 12 }}
        {{- if $envAll.Values.ntp }}
        ntp: {{ $envAll.Values.ntp | toYaml | nindent 10 }}
        {{- end }}
      preRKE2Commands:
        - | {{ tuple $envAll $machine_deployment_def.node_class | include "get_node_class_grub_command" | nindent 10 }}
        - | {{ include "kernel-inotify-limits" $envAll | nindent 10 }}
        {{- if ne ($reserved_system_cores | int) 0 }}
        - /opt/rke2/sylva-manifests/kubelet-cpu-isol-update.sh &
        {{- end }}
        {{- if $envAll.Values.proxies.http_proxy }}
        - export HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
        - export HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
        - export NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
        {{- end }}
        {{- include "rke2-alias-commands" (tuple "md") | nindent 8 }}
        {{/*
        Verify if the local binaries are the same version as the requested one
        */}}
        - | {{- include "check-rke2-version" $envAll | nindent 10 }}
      {{- if $md_additional_commands.pre_bootstrap_commands }}
      additional_preRKE2Commands:
        {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 8 }}
      {{- end }}
      files:
      {{ $rke2ctfiles := list }}
      {{ $rke2ctfiles = include "rke2_config_toml" $envAll | append $rke2ctfiles -}}
      {{ if ne ($reserved_system_cores | int) 0 -}}
        {{- $rke2ctfiles = include "kubelet-cpu-isol-update" $envAll | append $rke2ctfiles -}}
        {{- $rke2ctfiles = include "define_isolated_cpus" $envAll | append $rke2ctfiles -}}
      {{- end }}
      {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
          {{- $rke2ctfiles = include "registry_mirrors" $envAll | append $rke2ctfiles -}}
      {{- end }}
      {{- if $envAll.Values.proxies.http_proxy }}
          {{- $rke2ctfiles = include "rke2_agent_containerd_proxy" $envAll | append $rke2ctfiles -}}
      {{- end }}
      {{- $rke2ctfiles = include "rke2-kubelet-config-file" (tuple $envAll "kubelet_config_file_options" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) | append $rke2ctfiles -}}
      {{- $hasVol := or $machine_deployment_def.additional_volume $envAll.Values.additional_volume }}
      {{- $hasResize := or $machine_deployment_def.logical_volumes_resize $envAll.Values.logical_volumes_resize }}
      {{- if or $hasVol $hasResize }}
          {{- if ne $machine_deployment_def.infra_provider "capo" }}
              {{- fail "Error: additional_volume and/or logical_volumes_resize only work with infra_provider='capo'" }}
          {{- end }}
          {{- if (and $hasVol $hasResize) }}
              {{- $rke2ctfiles = include "sylva-growparts-resize" $hasResize | append $rke2ctfiles -}}
          {{- else if $hasResize }}
              {{- fail (printf "logical_volumes_resize has been defined without additional volume for %s" (index $machine_deployment_def.labels "sylva/md-name")) }}
          {{- end }}
      {{- end }}

      {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) $machine_deployment_def.additional_files }}
      {{- if $additional_files }}
          {{- $rke2ctfiles = tuple $envAll $additional_files | include "additional_files" | append $rke2ctfiles -}}
      {{- end }}
      {{- if $rke2ctfiles -}}
        {{- range $rke2ctfiles -}}
          {{ . | nindent 8 }}
        {{- end }}
      {{- else }}
        []
      {{- end }}
      {{- $md_rke2_nodeAnnotations := mergeOverwrite (deepCopy $envAll.Values.rke2.nodeAnnotations) (deepCopy ($machine_deployment_def.rke2.nodeAnnotations | default dict)) $node_class_nodeAnnotations }}
      postRKE2Commands:
        - set -e
        {{- if $envAll.Values.enable_longhorn }}
          {{- $kubectl_command := "/var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig" }}
        - | {{ tuple $machine_deployment_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 10 }}
        {{- end }}
        {{- if (and $hasVol $hasResize) }}
        - sudo sh /usr/bin/sylva-growparts-resize
        - sudo fdisk -l
        {{- end }}
      {{- if $md_additional_commands.post_bootstrap_commands }}
      additional_postRKE2Commands:
        {{ $md_additional_commands.post_bootstrap_commands | toYaml | nindent 8 }}
      {{- end }}
      {{/* workaround for the fact that CABPR v0.2.0 RKE2ConfigTemplate.spec.template.spec.agentConfig.nodeAnnotations does not result in node annotations; see https://gitlab.com/sylva-projects/sylva-core/-/issues/417#note_1668330146 */}}
      {{- if $md_rke2_nodeAnnotations -}}
        {{ range $node_annotation_key, $node_annotation_value := $md_rke2_nodeAnnotations }}
        - /var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig annotate node $(hostname) {{ printf "%s=\"%s\"" $node_annotation_key $node_annotation_value }}
        {{- end -}}
      {{- end }}

{{- end }}

{{/* Convert dict `key: value` to list `key=value` and move additional commands to the end of command lists */}}
{{- define "cabpr-post-configtemplate-resource" -}}
  {{- $_ := set .spec.template.spec.agentConfig.kubelet "extraArgs" (. | dig "spec" "template" "spec" "agentConfig" "kubelet" "extraArgs" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.template.spec.agentConfig "nodeLabels" (. | dig "spec" "template" "spec" "agentConfig" "nodeLabels" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.template.spec.agentConfig "nodeTaints" (. | dig "spec" "template" "spec" "agentConfig" "nodeTaints" dict | include "transform_dict_to_list" | fromYamlArray) -}}

  {{- $_ := concat .spec.template.spec.preRKE2Commands (.spec.template.spec.additional_preRKE2Commands | default list) | set .spec.template.spec "preRKE2Commands"  -}}
  {{- $_ := unset .spec.template.spec "additional_preRKE2Commands" -}}

  {{- $_ := concat .spec.template.spec.postRKE2Commands (.spec.template.spec.additional_postRKE2Commands | default list) | set .spec.template.spec "postRKE2Commands"  -}}
  {{- $_ := unset .spec.template.spec "additional_postRKE2Commands" -}}
{{- end -}}
