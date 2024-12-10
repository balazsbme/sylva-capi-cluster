{{- define "RKE2ControlPlaneSpec-2" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $machine_template_resource_kind := index . 2 -}}
  {{- $machine_template_resource_name := index . 3 -}}

  {{/*********** Initialize the components of the RKE2ControlPlane.spec fields */}}
  {{- $base := include "base-RKE2ControlPlaneSpec-2" (tuple $envAll $control_plane_def $machine_template_resource_kind $machine_template_resource_name) | fromYaml }}
  {{- $infra := include (printf "%s-RKE2ControlPlaneSpec" $envAll.Values.capi_providers.infra_provider) $envAll | fromYaml }}

  {{/*********** Initialize agentConfig fields that are dict in value but should be list */}}
  {{- $kubelet_extra_args := mergeOverwrite (deepCopy ($base.agentConfig.kubelet.extraArgs | default "{}" | fromYaml)) (deepCopy ($infra.agentConfig.kubelet.extraArgs| default dict))  | include "transform_dict_to_list" | fromYamlArray }}
  {{- $node_labels := mergeOverwrite (deepCopy ($base.agentConfig.nodeLabels| default dict)) (deepCopy ($infra.agentConfig.nodeLabels | default dict))  | include "transform_dict_to_list" | fromYamlArray }}
  {{- $node_taints := mergeOverwrite (deepCopy ($base.agentConfig.nodeTaints| default dict)) (deepCopy ($infra.agentConfig.nodeTaints| default dict))  | include "transform_dict_to_list" | fromYamlArray }}

  {{- $controlPlane_additional_commands := deepCopy (tuple $envAll "additional_commands" $control_plane_def.node_class | include "get_node_class_argument" | fromYaml) -}}

  {{/*********** Append user-provided API Cert SANs over infra ones */}}
  {{- $APICertSANs := concat (dig "serverConfig" "tlsSan" list $infra) ($envAll.Values.cluster_api_cert_extra_SANs | default list) }}

version: {{ $envAll.Values.k8s_version }}
replicas: {{ $control_plane_def.control_plane_replicas }}
infrastructureRef:
  apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
  kind: {{ $machine_template_resource_kind }}
  name: {{ $machine_template_resource_name }}
agentConfig: {{ mergeOverwrite (omit (deepCopy $base.agentConfig) "kubelet" "nodeLabels" "nodeTaints") ( omit (deepCopy $infra.agentConfig) "kubelet" "nodeLabels" "nodeTaints") (dict "kubelet" (dict "extraArgs" $kubelet_extra_args)) (dict "nodeLabels" $node_labels) (dict "nodeTaints" $node_taints) | toYaml | nindent 2 }}
serverConfig: {{ mergeOverwrite (deepCopy ($base.serverConfig | default dict)) (deepCopy ($infra.serverConfig | default dict)) (dict "tlsSan" $APICertSANs) | toYaml | nindent 2 }}
{{- $cp_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
{{- if $control_plane_def.additional_commands }}
  {{- tuple $cp_additional_commands $control_plane_def.additional_commands $controlPlane_additional_commands | include "merge-append" }}
{{- end }}
  {{- $base_merged_infra := dict }}
  {{- tuple $base_merged_infra $base $infra | include "merge-append" }}
preRKE2Commands:
  {{ $base_merged_infra.preRKE2Commands | toYaml | nindent 2 }}
{{- if $cp_additional_commands.pre_bootstrap_commands }}
  {{- $cp_additional_commands.pre_bootstrap_commands | toYaml | nindent 2 }}
{{- end }}
files: {{ concat $base.files $infra.files | default list | toYaml | nindent 2 }}
registrationMethod: {{ $infra.registrationMethod | default $base.registrationMethod }}
registrationAddress: {{ $infra.registrationAddress | default $base.registrationAddress }}
postRKE2Commands:
  {{ $base_merged_infra.postRKE2Commands | toYaml | nindent 2 }}
{{- if $cp_additional_commands.post_bootstrap_commands }}
  {{ $cp_additional_commands.post_bootstrap_commands | toYaml | nindent 2 }}
{{- end }}
{{ include "control-plane-rollout-strategy" $envAll }}
{{- end }}


{{- define "base-RKE2ControlPlaneSpec-2" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $machine_template_resource_kind := index . 2 -}}
  {{- $machine_template_resource_name := index . 3 -}}

version: {{ $envAll.Values.k8s_version }}
replicas: {{ $control_plane_def.control_plane_replicas }}
infrastructureRef:
  apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
  kind: {{ $machine_template_resource_kind }}
  name: {{ $machine_template_resource_name }}
agentConfig:
{{- if $envAll.Values.cis_profile }}
  cisProfile: {{ $envAll.Values.cis_profile }}
{{- end }}
  additionalUserData:
    config: |{{ mergeOverwrite (deepCopy $envAll.Values.rke2.additionalUserData.config) (deepCopy $envAll.Values.control_plane.rke2.additionalUserData.config) | toYaml | nindent 6 }}
    strict: {{ pluck "strict" $envAll.Values.rke2.additionalUserData $envAll.Values.control_plane.rke2.additionalUserData | last | default false | toYaml }}
  nodeLabels:
    {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeLabels | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeLabel | default dict)) (deepCopy (tuple $envAll "nodeLabels" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 4 }}
  nodeAnnotations: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeAnnotations | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeAnnotations | default dict)) (deepCopy (tuple $envAll "nodeAnnotations" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 4 }}
  airGapped: {{ $envAll.Values.air_gapped }}
  nodeTaints: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeTaints | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeTaints | default dict)) (deepCopy (tuple $envAll "nodeTaints" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 4 }}
  kubelet:
    extraArgs:
      {{ mergeOverwrite (dict "config" "kubelet-configuration-file.yaml") (deepCopy ($envAll.Values.kubelet_extra_args | default dict )) (deepCopy ($envAll.Values.control_plane.kubelet_extra_args | default dict )) (deepCopy (tuple $envAll "kubelet_extra_args" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | include "quote-dict-values" | toYaml | indent 6 }}
  {{- if $envAll.Values.ntp }}
  ntp:
{{ $envAll.Values.ntp | toYaml | indent 4 }} {{/* this line needs to have no leading spaces to ensure correct rendering */}}
  {{- end }}
serverConfig:
  cni: {{ $envAll.Values.cni.default_provider }}
  disableComponents:
    pluginComponents:
      - rke2-ingress-nginx
  {{- if $envAll.Values.etcd }}
  etcd:
    customConfig:
      extraArgs:
      {{- range $key, $value := $envAll.Values.etcd }}
        - {{ $key }}={{ $value }}
      {{ end -}}
  {{- end }}
preRKE2Commands:
  - | {{ tuple $envAll $envAll.Values.control_plane.node_class | include "get_node_class_grub_command" | nindent 4 }}
  - | {{ include "kernel-inotify-limits" $envAll | nindent 4 }}
  {{- if $envAll.Values.proxies.http_proxy }}
  - export HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
  - export HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
  - export NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
  {{- end }}
  {{- include "rke2-alias-commands" (tuple "cp") | nindent 2 }}
  {{/*
  Verify if the local binaries are the same version as the requested one and delete the installer if they are not
  */}}
  - | {{- include "check-rke2-version" $envAll | nindent 4 }}
  {{/*
  Install service that exposes api on the VIP (except on capd where it is not defined)
  */}}
  {{- if not (eq $envAll.Values.capi_providers.infra_provider "capd") }}
  - systemctl enable --now kube-api-vip-dnat.service
  {{- end }}
files:
{{ $rke2cpfiles := list }}
{{- $rke2cpfiles = include "rke2-kubelet-config-file" (tuple $envAll "kubelet_config_file_options" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) | append $rke2cpfiles -}}
{{- $rke2cpfiles = include "sylva-manifests-install" $envAll | append $rke2cpfiles -}}
{{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
    {{- $rke2cpfiles = include "registry_mirrors" $envAll | append $rke2cpfiles  -}}
{{- end }}
{{- if $envAll.Values.proxies.http_proxy }}
    {{- $rke2cpfiles = include "rke2_server_containerd_proxy" $envAll | append $rke2cpfiles -}}
    {{- $rke2cpfiles = include "rke2_agent_containerd_proxy" $envAll | append $rke2cpfiles -}}
{{- end }}
{{- if or (eq $envAll.Values.capi_providers.infra_provider "capo") (eq $envAll.Values.capi_providers.infra_provider "capv") (eq $envAll.Values.capi_providers.infra_provider "capm3") }}
    {{- $rke2cpfiles = include "kubernetes_rke2_metallb" $envAll | append $rke2cpfiles  -}}
    {{- $rke2cpfiles = include "kubernetes_rke2_metallb_l3" $envAll | append $rke2cpfiles  -}}
    {{- $rke2cpfiles = include "kubernetes_rke2_vip" $envAll | append $rke2cpfiles  -}}
    {{- $rke2cpfiles = include "kubernetes_rke2_api_vip_svc" $envAll | append $rke2cpfiles  -}}
    {{- $rke2cpfiles = include "kubernetes_rke2_api_vip_rule" $envAll | append $rke2cpfiles  -}}
    {{- $rke2cpfiles = include "rke2_config_toml" $envAll | append $rke2cpfiles  -}}
{{- if (eq $envAll.Values.cni.default_provider "calico") }}
    {{- $rke2cpfiles = include "rke2_calico_helm_chart_config" $envAll | append $rke2cpfiles -}}
{{- end }}
    {{- $rke2cpfiles = include "rke2_coredns_helm_chart_config" $envAll | append $rke2cpfiles -}}
{{- end }}
{{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) (deepCopy $envAll.Values.control_plane.additional_files) }}
{{- if $additional_files }}
    {{- $rke2cpfiles = tuple $envAll $additional_files | include "additional_files" | append $rke2cpfiles -}}
{{- end }}
{{- if $envAll.Values.audit_policies }}
    {{- $rke2cpfiles = include "audit_policy_config_file" $envAll | append $rke2cpfiles -}}
{{- end }}
{{- if $rke2cpfiles -}}
{{- range $rke2cpfiles }}
{{ $envAll | indent 2 }} {{/* this line needs to have no leading spaces to ensure correct rendering */}}
{{- end }}
{{- else }}
    []
{{- end }}
registrationMethod: address
registrationAddress: {{ $envAll.Values.cluster_virtual_ip }}
postRKE2Commands:
  - set -e
  - timeout 900 /opt/rke2/sylva-manifests/manifests-install.sh
  {{- if $envAll.Values.enable_longhorn }}
  - | {{ tuple $envAll.Values.capi_providers.infra_provider "cabpr" "cp" | include "shell-longhorn-node-metadata" | nindent 4 }}
  {{- end }}

{{- end -}}
