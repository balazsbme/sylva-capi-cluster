{{- define "KubeadmConfigTemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $machine_kubelet_extra_args := $machine_deployment_def.kubelet_extra_args -}}
  {{- $machine_kubeadm := $machine_deployment_def.kubeadm -}}
  {{- $machine_additional_files := $machine_deployment_def.additional_files -}}
  {{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

  {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- tuple $md_additional_commands $machine_deployment_def.additional_commands | include "merge-append" }}

spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          kubeletExtraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) $machine_kubelet_extra_args | include "quote-dict-values" | nindent 12 }}
      {{- if $envAll.Values.ntp }}
      ntp: {{ $envAll.Values.ntp | toYaml | nindent 8 }}
      {{- end }}
      preKubeadmCommands:
        - | {{- include "kubeadm-alias-commands" (tuple "md") | nindent 8 }}
        - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
        - | {{ include "kernel-inotify-limits" $envAll | nindent 10 }}
        - | {{ include "containerd-config.toml-registry-config" $envAll | nindent 10 }}
      {{- if $md_additional_commands.pre_bootstrap_commands }}
      additional_preKubeadmCommands:
        {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 8 }}
      {{- end }}
      files:
      {{- $kubeadmctfiles := list -}}
      {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") -}}
          {{-  $kubeadmctfiles = include "registry_mirrors" $envAll | append $kubeadmctfiles -}}
      {{- end }}
      {{- if $envAll.Values.proxies.http_proxy }}
          {{-  $kubeadmctfiles = include "containerd_proxy_conf" $envAll | append $kubeadmctfiles -}}
      {{- end }}
      {{- $hasVol := or $machine_deployment_def.additional_volume $envAll.Values.additional_volume }}
      {{- $hasResize := or $machine_deployment_def.logical_volumes_resize $envAll.Values.logical_volumes_resize }}
      {{- if or $hasVol $hasResize }}
          {{- if ne $machine_deployment_def.infra_provider "capo" }}
              {{- fail "Error: additional_volume and/or logical_volumes_resize only work with infra_provider='capo'" }}
          {{- end }}
          {{- if (and $hasVol $hasResize) }}
              {{- $kubeadmctfiles = include "sylva-growparts-resize" $hasResize | append $kubeadmctfiles -}}
          {{- else if $hasResize }}
              {{- fail (printf "logical_volumes_resize has been defined without additional volume for %s" (index $machine_deployment_def.labels "sylva/md-name")) }}
          {{- end }}
      {{- end }}
      {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) $machine_additional_files }}
      {{- if $additional_files }}
          {{- $kubeadmctfiles = tuple $envAll $additional_files | include "additional_files" | append $kubeadmctfiles -}}
      {{- end }}
      {{- if $kubeadmctfiles }}
          {{- range $kubeadmctfiles -}}
              {{ . | nindent 8 }}
          {{- end }}
      {{- else }}
              []
      {{- end }}
      users: {{ mergeOverwrite (deepCopy ($envAll.Values.kubeadm | default dict)) $machine_kubeadm | dig "users" list | toYaml | nindent 14 }}
      postKubeadmCommands:
        - set -e
        {{- if $envAll.Values.enable_longhorn }}
          {{- $kubectl_command := "kubectl --kubeconfig /etc/kubernetes/kubelet.conf" }}
        - | {{ tuple $machine_deployment_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 10 }}
        {{- end }}
        {{- if (and $hasVol $hasResize) }}
        - sudo sh /usr/bin/sylva-growparts-resize
        - sudo fdisk -l
        {{- end }}
{{- end }}

{{/* Move additional commands to the end of command lists */}}
{{- define "cabpk-post-configtemplate-resource" -}}
  {{- $_ := concat .spec.template.spec.preKubeadmCommands (.spec.template.spec.additional_preKubeadmCommands | default list) | set .spec.template.spec "preKubeadmCommands"  -}}
  {{- $_ := unset .spec.template.spec "additional_preKubeadmCommands" -}}
{{- end -}}
