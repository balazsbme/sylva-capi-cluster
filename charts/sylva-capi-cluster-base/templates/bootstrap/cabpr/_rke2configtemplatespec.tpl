{{- define "RKE2Config-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}
  {{- $osdetail := include "get-os-details" (tuple $envAll (printf ".<infra>/.machine_deployment_default.<infra>/.machine_deployments.%s.<infra>" $machine_deployment_def.machinedeployment_name) $machine_deployment_def) | fromYaml -}}

  {{- $node_class_additional_commands := deepCopy (tuple $envAll "additional_commands" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}
  {{- $node_class_nodeAnnotations := deepCopy (tuple $envAll "nodeAnnotations" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}

  {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- tuple $md_additional_commands $machine_deployment_def.additional_commands $node_class_additional_commands| include "merge-append" }}

  {{- $reserved_system_cores := tuple $envAll "kernel_cmdline" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml | dig "reserved_system_cores" 0 -}}

spec:
  agentConfig:
  {{- if $envAll.Values.cis_profile }}
    cisProfile: {{ $envAll.Values.cis_profile }}
  {{- end }}
    format: {{ $envAll.Values.agent_config_format }}
    additionalUserData:
      config: |{{ mergeOverwrite (deepCopy $envAll.Values.rke2.additionalUserData.config) (deepCopy $machine_deployment_def.rke2.additionalUserData.config) | toYaml | nindent 8 }}
      strict: {{ pluck "strict" $envAll.Values.rke2.additionalUserData $machine_deployment_def.rke2.additionalUserData | last | default false | toYaml }}
    nodeLabels:
      {{  mergeOverwrite (deepCopy $envAll.Values.rke2.nodeLabels) (deepCopy ($machine_deployment_def.rke2.nodeLabels | default dict)) (deepCopy (tuple $envAll "nodeLabels" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 6 }}
    {{/*
    CABPR v0.2.0 RKE2ConfigTemplate.spec.template.spec.agentConfig.nodeAnnotations does not result in node annotations; see https://gitlab.com/sylva-projects/sylva-core/-/issues/417#note_1668330146
    nodeAnnotations: {{ mergeOverwrite (deepCopy $envAll.Values.rke2.nodeAnnotations) ($machine_deployment_def.rke2.nodeAnnotations | default dict) | toYaml | nindent 4 }}
    */}}
    airGapped: {{ $envAll.Values.air_gapped }}
    nodeTaints: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeTaints | default dict )) (deepCopy ($machine_deployment_def.rke2.nodeTaints | default dict)) (deepCopy (tuple $envAll "nodeTaints" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 6 }}
    kubelet:
      extraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (dict "config" "/var/lib/rancher/rke2/server/kubelet-configuration-file.yaml") (deepCopy $machine_deployment_def.kubelet_extra_args) (deepCopy (tuple $envAll "kubelet_extra_args" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) | include "quote-dict-values" | nindent 8 }}
    {{- if $envAll.Values.ntp }}
    ntp: {{ $envAll.Values.ntp | toYaml | nindent 6 }}
    {{- end }}
    {{- if $envAll.Values.rke2.systemDefaultRegistry }}
    systemDefaultRegistry: {{ $envAll.Values.rke2.systemDefaultRegistry }}
    {{- end }}
  preRKE2Commands:
    - set -e
    {{- if and (eq $envAll.Values.cni.default_provider "cilium") (ne $envAll.Values.capi_providers.infra_provider "capd") }}
    - echo 'net.ipv4.conf.all.route_localnet = 1' | sudo tee /etc/sysctl.d/99-route-localnet.conf
    - sysctl -p /etc/sysctl.d/99-route-localnet.conf
    {{- end }}
    - | {{ tuple $envAll $machine_deployment_def.node_class | include "get_node_class_grub_command" | nindent 6 }}
    {{- if $envAll.Values.proxies.http_proxy }}
    - export HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
    - export HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
    - export NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
    {{- end }}
    {{- if eq $envAll.Values.agent_config_format "cloud-config" }}
    - | {{ include "kernel-inotify-limits" $envAll | nindent 6 }}
      {{- if ne ($reserved_system_cores | int) 0 }}
    - /opt/sylva/bin/kubelet-cpu-isol-update.sh &
      {{- end }}
    {{- include "rke2-alias-commands" (tuple "md") | nindent 4 }}
    {{- else }}
    - shopt -s expand_aliases
    - alias kubectl="KUBECONFIG=/etc/rancher/rke2/rke2.yaml /var/lib/rancher/rke2/bin/kubectl"
    {{- end }}
    {{/*
    Verify if the local binaries are the same version as the requested one
    */}}
    - | {{- include "check-rke2-version" $envAll | nindent 6 }}
    - /opt/sylva/bin/sylva-update-ca.sh
    - | {{ include "host-entries" $envAll.Values | nindent 6 }}
  {{- if $md_additional_commands.pre_bootstrap_commands }}
  additional_preRKE2Commands:
    {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  gzipUserData: {{ $envAll.Values.rke2.gzipUserData | default false }}
  files:
  {{ $rke2ctfiles := list }}
  {{ $rke2ctfiles = include "rke2_config_toml" $envAll | append $rke2ctfiles -}}
  {{ if ne ($reserved_system_cores | int) 0 -}}
    {{- $rke2ctfiles = include "kubelet-cpu-isol-update" $envAll | append $rke2ctfiles -}}
    {{- $rke2ctfiles = include "define_isolated_cpus" $envAll | append $rke2ctfiles -}}
  {{- end }}
  {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
      {{- $rke2ctfiles = include "registry_mirrors" (tuple $envAll "") | append $rke2ctfiles -}}
  {{- end }}
  {{- if $envAll.Values.proxies.http_proxy }}
      {{- $rke2ctfiles = include "rke2_agent_containerd_proxy" $envAll | append $rke2ctfiles -}}
  {{- end }}
  {{- $rke2ctfiles = include "rke2-kubelet-config-file" (tuple $envAll "kubelet_config_file_options" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) | append $rke2ctfiles -}}

  {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) $machine_deployment_def.additional_files }}
  {{- if $additional_files }}
      {{- $rke2ctfiles = tuple $envAll $additional_files | include "additional_files" | append $rke2ctfiles -}}
  {{- end }}
  {{- $rke2ctfiles = include "additional_ca" $envAll.Values | append $rke2ctfiles -}}
  {{- if $rke2ctfiles -}}
    {{- range $rke2ctfiles -}}
      {{ . | nindent 4 }}
    {{- end }}
  {{- else }}
    []
  {{- end }}
  {{- $md_rke2_nodeAnnotations := mergeOverwrite (deepCopy $envAll.Values.rke2.nodeAnnotations) (deepCopy ($machine_deployment_def.rke2.nodeAnnotations | default dict)) $node_class_nodeAnnotations }}
  postRKE2Commands:
    - set -e
    {{- $kubectl_command := "/var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig" }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ tuple $machine_deployment_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 6 }}
    {{- end }}
    - {{ $kubectl_command }} label node $(hostname) {{ index $osdetail "node-labels" }}
  {{- if $md_additional_commands.post_bootstrap_commands }}
  additional_postRKE2Commands:
    {{ $md_additional_commands.post_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  {{/* workaround for the fact that CABPR v0.2.0 RKE2ConfigTemplate.spec.template.spec.agentConfig.nodeAnnotations does not result in node annotations; see https://gitlab.com/sylva-projects/sylva-core/-/issues/417#note_1668330146 */}}
  {{- if $md_rke2_nodeAnnotations -}}
    {{ range $node_annotation_key, $node_annotation_value := $md_rke2_nodeAnnotations }}
    - /var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig annotate node $(hostname) {{ printf "%s=\"%s\"" $node_annotation_key $node_annotation_value }}
    {{- end -}}
  {{- end }}

{{- end }}

{{- define "RKE2ConfigTemplate-resource-overlay" }}
spec:
  template: {{ include "RKE2Config-resource-overlay" . | nindent 4 }}
{{- end }}

{{/* Convert dict `key: value` to list `key=value` and move additional commands to the end of command lists */}}
{{- define "cabpr-post-configtemplate-resource" -}}
  {{- $_ := set .spec.template.spec.agentConfig.kubelet "extraArgs" (. | dig "spec" "template" "spec" "agentConfig" "kubelet" "extraArgs" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.template.spec.agentConfig "nodeLabels" (. | dig "spec" "template" "spec" "agentConfig" "nodeLabels" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.template.spec.agentConfig "nodeTaints" (. | dig "spec" "template" "spec" "agentConfig" "nodeTaints" dict | include "transform_dict_to_list" | fromYamlArray) -}}

  {{- $_ := concat .spec.template.spec.preRKE2Commands (.spec.template.spec.additional_preRKE2Commands | default list) | set .spec.template.spec "preRKE2Commands" -}}
  {{- $_ := unset .spec.template.spec "additional_preRKE2Commands" -}}

  {{- $_ := concat .spec.template.spec.postRKE2Commands (.spec.template.spec.additional_postRKE2Commands | default list) | set .spec.template.spec "postRKE2Commands" -}}
  {{- $_ := concat .spec.template.spec.postRKE2Commands (list "/var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig annotate node $(hostname) post-commands-executed=true") | set .spec.template.spec "postRKE2Commands" -}}
  {{- $_ := unset .spec.template.spec "additional_postRKE2Commands" -}}
{{- end -}}
