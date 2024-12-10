{{- define "RKE2ControlPlaneResource-hook" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

  {{/*********** Initialize the components of the RKE2ControlPlane.spec fields */}}
  {{- $base := include "base-RKE2ControlPlaneSpec" $envAll | fromYaml -}}
  {{- $infra := include (printf "%s-RKE2ControlPlaneSpec" $envAll.Values.capi_providers.infra_provider) $envAll | fromYaml -}}

  {{/*********** Initialize agentConfig fields that are dict in value but should be list */}}
  {{- $kubelet_extra_args := mergeOverwrite (deepCopy ($base.agentConfig.kubelet.extraArgs | default "{}" | fromYaml)) (deepCopy ($infra.agentConfig.kubelet.extraArgs| default dict))  | include "transform_dict_to_list" | fromYamlArray -}}
  {{- $node_labels := mergeOverwrite (deepCopy ($base.agentConfig.nodeLabels| default dict)) (deepCopy ($infra.agentConfig.nodeLabels | default dict))  | include "transform_dict_to_list" | fromYamlArray -}}
  {{- $node_taints := mergeOverwrite (deepCopy ($base.agentConfig.nodeTaints| default dict)) (deepCopy ($infra.agentConfig.nodeTaints| default dict))  | include "transform_dict_to_list" | fromYamlArray -}}

  {{- $controlPlane_additional_commands := deepCopy (tuple $envAll "additional_commands" $control_plane_def.node_class | include "get_node_class_argument" | fromYaml) -}}

  {{/*********** Append user-provided API Cert SANs over infra ones */}}
  {{- $APICertSANs := concat (dig "serverConfig" "tlsSan" list $infra) ($envAll.Values.cluster_api_cert_extra_SANs | default list) -}}


spec:
  version: {{ $envAll.Values.k8s_version }}
  replicas: {{ $control_plane_def.control_plane_replicas }}
  infrastructureRef:
    apiVersion: {{ include "getApiVersion" $control_plane_def.machinetemplate_resource_kind }}
    kind: {{ $control_plane_def.machinetemplate_resource_kind }}
    name: {{ $control_plane_def.machinetemplate_resource_name }}
  agentConfig: {{ mergeOverwrite (omit (deepCopy $base.agentConfig) "kubelet" "nodeLabels" "nodeTaints") ( omit (deepCopy $infra.agentConfig) "kubelet" "nodeLabels" "nodeTaints") (dict "kubelet" (dict "extraArgs" $kubelet_extra_args)) (dict "nodeLabels" $node_labels) (dict "nodeTaints" $node_taints) | toYaml | nindent 4 }}
  serverConfig: {{ mergeOverwrite (deepCopy ($base.serverConfig | default dict)) (deepCopy ($infra.serverConfig | default dict)) (dict "tlsSan" $APICertSANs) | toYaml | nindent 4 }}
{{- $cp_additional_commands := dict -}}
{{- if $control_plane_def.additional_commands }}
  {{- tuple $cp_additional_commands $control_plane_def.additional_commands $controlPlane_additional_commands | include "merge-append" }}
{{- end }}
  {{- $base_merged_infra := dict }}
  {{- tuple $base_merged_infra $base $infra | include "merge-append" }}
  preRKE2Commands:
    {{ $base_merged_infra.preRKE2Commands | toYaml | nindent 4 }}
{{- if $cp_additional_commands.pre_bootstrap_commands }}
    {{- $cp_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
{{- end }}
  files: {{ concat $base.files $infra.files | default list | toYaml | nindent 4 }}
  registrationMethod: {{ $infra.registrationMethod | default $base.registrationMethod }}
  registrationAddress: {{ $infra.registrationAddress | default $base.registrationAddress }}
  postRKE2Commands:
    {{ $base_merged_infra.postRKE2Commands | toYaml | nindent 4 }}
{{- if $cp_additional_commands.post_bootstrap_commands }}
    {{ $cp_additional_commands.post_bootstrap_commands | toYaml | nindent 4 }}
{{- end }}
{{ include "control-plane-rollout-strategy" $envAll | indent 2 }}
{{- end }}
