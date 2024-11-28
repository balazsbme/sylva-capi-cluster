{{- define "KubeadmControlPlaneSpec" -}}
  {{- $envAll := first . -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $machine_template_resource_kind := index . 2 -}}
  {{- $machine_template_resource_name := index . 3 -}}

  {{/*********** Initialize the components of the KubeadmControlPlane.spec.kubeadmConfigSpec fields */}}
  {{- $base := include "base-kubeadmConfigSpec-CP" $envAll | fromYaml }}
  {{- $infra := include (printf "%s-kubeadmConfigSpec-CP" $envAll.Values.capi_providers.infra_provider) $envAll | fromYaml }}

  {{/*********** Set the default control_plane.kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($envAll.Values.control_plane.kubeadm) }}
  {{- $_ := set $envAll.Values.control_plane "kubeadm" (dict) -}}
  {{ end }}

  {{/*********** Set the default .kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($envAll.Values.kubeadm) }}
  {{- $_ := set $envAll.Values "kubeadm" (dict) -}}
  {{ end }}

  {{/*********** Append user-provided API Cert SANs over infra ones */}}
  {{- $APICertSANs := concat (dig "clusterConfiguration" "apiServer" "certSANs" list $infra) ($envAll.Values.cluster_api_cert_extra_SANs | default list) }}


replicas: {{ ternary "1" $envAll.Values.control_plane_replicas (eq $envAll.Values.capi_providers.infra_provider "capd") }}
version: {{ $envAll.Values.k8s_version }}
machineTemplate:
  nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
{{ if or (eq $envAll.Values.capi_providers.infra_provider "capo") (eq $envAll.Values.capi_providers.infra_provider "capv") }}
  metadata:
    labels:
      health-check: control-plane
{{ end }}
  infrastructureRef:
    apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
    kind: {{ $machine_template_resource_kind }}
    name: {{ $machine_template_resource_name }}
kubeadmConfigSpec:
  initConfiguration: {{ mergeOverwrite (deepCopy $base.initConfiguration) $infra.initConfiguration | toYaml | nindent 4 }}
  joinConfiguration: {{ mergeOverwrite (deepCopy $base.joinConfiguration) $infra.joinConfiguration | toYaml | nindent 4 }}
  clusterConfiguration: {{ mergeOverwrite (deepCopy $base.clusterConfiguration) (deepCopy $infra.clusterConfiguration) (dict "apiServer" (dict "certSANs" $APICertSANs )) | toYaml | nindent 4 }}
  {{- if and $envAll.Values.ntp (not (eq $envAll.Values.capi_providers.infra_provider "capd")) }} {{/* CAPD infra provider does not support NTP configuration for KubeadmControlPlane.spec.kubeadmConfigSpec */}}
  ntp: {{ mergeOverwrite (deepCopy $base.ntp) $infra.ntp | toYaml | nindent 4 }}
  {{- end }}
  # TODO: check if all infra providers can agree on same set of KubeadmControlPlane.spec.kubeadmConfigSpec.preKubeadmCommands
  {{- $cp_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- if $envAll.Values.control_plane.additional_commands }}
    {{- tuple $cp_additional_commands $envAll.Values.control_plane.additional_commands | include "merge-append" }}
  {{- end }}
    {{- $base_merged_infra := dict }}
    {{- tuple $base_merged_infra $base $infra | include "merge-append" }}
  preKubeadmCommands:
    {{ $base_merged_infra.preKubeadmCommands | toYaml | nindent 4 }}
  {{- if $cp_additional_commands.pre_bootstrap_commands }}
    {{- $cp_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  files: {{ concat $base.files $infra.files | default list | toYaml | nindent 4 }}
  postKubeadmCommands:
    {{ $base_merged_infra.postKubeadmCommands | toYaml | nindent 4 }}
  {{- if $cp_additional_commands.post_bootstrap_commands }}
    {{ $cp_additional_commands.post_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  users: {{ mergeOverwrite (deepCopy $envAll.Values.kubeadm) (deepCopy $envAll.Values.control_plane.kubeadm) | dig "users" list | toYaml | nindent 4 }}
{{ include "control-plane-rollout-strategy" $envAll }}

{{- end }}
