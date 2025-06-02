{{- /*

  This template build specific overlays to apply to build the controlplane from infra and bootstrap provided as parameter.

  A custom infra must provide a `xxx-infra-provider` named template which returns an object (please refer to README.md for more details)

  A custom bootstrap must provide a `xxx-bootstrap-cp-provider` named template which returns an object (please refer to README.md for more details)

*/ -}}
{{- define "controlplane-providers" -}}

{{- $infra := include (printf "%s-infra-provider" .infra_provider) . | fromYaml -}}
{{- $bootstrap := include (printf "%s-bootstrap-cp-provider" .bootstrap_provider) . | fromYaml -}}

{{- $_ := required (printf "The infra controlplane overlay must provide x-cluster resource kind using `cluster-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "cluster-kind") -}}
{{- $_ := required (printf "The infra controlplane overlay must provide x-machinetemplate resource kind using `machinetemplate-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "machinetemplate-kind") -}}

{{- $_ := required (printf "The infra controlplane overlay must provide x-controlplane resource kind using `controlplane-kind` property in `%s-bootstrap-cp-provider` named-template" .bootstrap_provider) (index $bootstrap "controlplane-kind") -}}

infra: {{- $infra | toYaml | nindent 2 }}
bootstrap: {{- $bootstrap | toYaml | nindent 2 }}

{{- end -}}


{{- /*

  This template serves as a starting point for generating CAPI (Cluster API) resources specific
  to the control plane component of a Kubernetes cluster.

  It takes into account overlays from both the underlying infrastructure and the bootstrap process
  when constructing these resources in sequence:
  - `controlplane_def`: used as context to build other objects
  - `cluster_resource`
  - `additional_resources`
  - `x_cluster_resource`
  - `machinetemplate_resource`
  - `controlplane_resource`

*/ -}}
{{- define "controlplane" -}}
  {{- $provider_config := include "controlplane-providers" .Values.capi_providers | fromYaml -}}

  {{- $controlplane_def := deepCopy .Values.capi_providers -}}
  {{- $controlplane_def := mergeOverwrite $controlplane_def .Values.control_plane -}}
  {{- $_ := set $controlplane_def "control_plane_replicas" .Values.control_plane_replicas -}}
  {{- $debug_controlplane_def := "controlplane_def = capi_providers + ..." -}}

  {{- /*********** Prepare complete labels used in generated object */ -}}
  {{- $_ := set $controlplane_def "labels" dict -}}
  {{- $_ := mergeOverwrite $controlplane_def.labels (deepCopy ($controlplane_def | dig "metadata" "labels" dict)) -}}
  {{- $_ := mergeOverwrite $controlplane_def.labels (include "sylva-capi-cluster.labels" . | fromYaml) -}}

  {{- /*********** Merge append the control_plane.additional_commands with additional_commands */ -}}
  {{- $control_plane_additional_commands := deepCopy (.Values.additional_commands | default dict) -}}
  {{- if .Values.control_plane.additional_commands }}
    {{- tuple $control_plane_additional_commands .Values.control_plane.additional_commands | include "merge-append" }}
  {{- end }}
  {{/*********** We add the /etc overlay as the last command before starting kubernetes, if we do it later it might break some pods using hostpaths on /etc  */}}
  {{- $_ := set $control_plane_additional_commands "pre_bootstrap_commands" (append $control_plane_additional_commands.pre_bootstrap_commands (include "shell-etc-overlay-mount" .)) -}}
  {{- $_ := set $controlplane_def "additional_commands" $control_plane_additional_commands -}}

  {{- /* Apply overlay from infra provider */ -}}
  {{- $overlay := $provider_config.infra | dig "controlplane" "controlplane-def-overlay" nil -}}
  {{- if $overlay -}}
    {{- $debug_controlplane_def = printf "%s < %s(infra controlplane-def-overlay)" $debug_controlplane_def $overlay -}}
    {{- tuple $controlplane_def (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- /* Apply overlay from bootstrap provider */ -}}
  {{- $overlay := $provider_config.bootstrap | dig "controlplane" "controlplane-def-overlay" nil -}}
  {{- if $overlay -}}
    {{- $debug_controlplane_def = printf "%s < %s(bootstrap controlplane-def-overlay)" $debug_controlplane_def $overlay -}}
    {{- tuple $controlplane_def (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- $_ := index $provider_config.infra "cluster-kind" | set $controlplane_def "cluster_resource_kind" -}}
  {{- $_ := .Values.name | set $controlplane_def "cluster_resource_name" -}}

  {{- $_ := index $provider_config.infra "machinetemplate-kind" | set $controlplane_def "machinetemplate_resource_kind" -}}

  {{- $_ := index $provider_config.bootstrap "controlplane-kind" | set $controlplane_def "controlplane_resource_kind" -}}
  {{- $_ := printf "%s-control-plane" .Values.name | set $controlplane_def "controlplane_resource_name" -}}

# {{ $debug_controlplane_def }} : {{ $controlplane_def | toJson }}

  {{- if (tuple . "cluster-resource" | include "in-resource-groups") -}}

    {{- /* Init Cluster resource */ -}}
    {{- $cluster_resource := tuple . $controlplane_def | include "ClusterResourceBase" | fromYaml -}}
    {{- $debug_cluster_resource := "cluster_resource = ClusterResourceBase" -}}

    {{- /* Apply overlay from infra provider */ -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- $debug_cluster_resource = printf "%s < %s(infra cluster-resource-overlay)" $debug_cluster_resource $overlay -}}
      {{- tuple $cluster_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- /* Apply overlay from bootstrap provider */ -}}
    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- $debug_cluster_resource = printf "%s < %s(bootstrap cluster-resource-overlay)" $debug_cluster_resource $overlay -}}
      {{- tuple $cluster_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end }}

---
# {{ $debug_cluster_resource }}
{{ $cluster_resource | toYaml }}
  {{- end }}

  {{- $addition_resources_template := $provider_config.infra | dig "controlplane" "additional-resources" nil -}}
  {{- if $addition_resources_template }}
    {{- $_ := set $controlplane_def "debug" (printf "+ %s(infra additional-resources)" $addition_resources_template) }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
  {{- end -}}

  {{- $addition_resources_template := $provider_config.bootstrap | dig "controlplane" "additional-resources" nil -}}
  {{- if $addition_resources_template }}
    {{- $_ := set $controlplane_def "debug" (printf "+ %s(bootstrap additional-resources)" $addition_resources_template) }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
  {{- end -}}


  {{- if tuple . "base" | include "in-resource-groups" }}

    {{- /* Init X-Cluster resource */ -}}
    {{- $x_cluster_resource := tuple . $controlplane_def | include "XClusterResourceBase" | fromYaml -}}
    {{- $debug_x_cluster_resource := "x_cluster_resource = XClusterResourceBase" -}}

    {{- /* Apply overlay from infra provider */ -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "x-cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- $debug_x_cluster_resource = printf "%s < %s(infra x-cluster-resource-overlay)" $debug_x_cluster_resource $overlay -}}
      {{- tuple $x_cluster_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- /* Apply overlay from bootstrap provider */ -}}
    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "x-cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- $debug_x_cluster_resource = printf "%s < %s(bootstrap x-cluster-resource-overlay)" $debug_x_cluster_resource $overlay -}}
      {{- tuple $x_cluster_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end }}

---
# {{ $debug_x_cluster_resource }}
{{ $x_cluster_resource | toYaml }}

    {{- /* Init MachineTemplate resource */ -}}
    {{- $machinetemplate_resource := tuple . $controlplane_def | include "MachineTemplateResourceBase-CP" | fromYaml -}}
    {{- $debug_machinetemplate_resource := "machinetemplate_resource = MachineTemplateResourceBase-CP" -}}

    {{- /* Apply overlay from infra provider */ -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "machinetemplate-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- $debug_machinetemplate_resource = printf "%s < %s(infra machinetemplate-resource-overlay)" $debug_machinetemplate_resource $overlay -}}
      {{- tuple $machinetemplate_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- /* Compute MachineTemplate resource name */ -}}
    {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource.spec -}}
    {{- $machinetemplate_name_spec_preprocess := $provider_config.infra | dig "controlplane" "machinetemplate-name-spec-preprocess" nil -}}
    {{- if $machinetemplate_name_spec_preprocess -}}
      {{- $machinetemplate_resource_spec_for_name = $machinetemplate_resource_spec_for_name | include $machinetemplate_name_spec_preprocess -}}
    {{- end -}}
    {{- $_ := set $machinetemplate_resource.metadata "name" (printf "%s-cp-%s" .Values.name ($machinetemplate_resource_spec_for_name | toYaml | sha1sum | trunc 10)) }}
    {{- $_ := set $controlplane_def "machinetemplate_resource_name" $machinetemplate_resource.metadata.name }}

---
# {{ $debug_machinetemplate_resource }}
{{ $machinetemplate_resource | toYaml }}

    {{- /* Init ControlPlane resource */ -}}
    {{- $controlplane_resource := tuple . $controlplane_def | include "ControlPlaneResourceBase" | fromYaml -}}
    {{- $debug_controlplane_resource := "controlplane_resource = ControlPlaneResourceBase" -}}

    {{- /* Apply overlay from bootstrap provider */ -}}
    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "controlplane-resource-overlay" nil -}}
    {{- if $overlay }}
      {{- $debug_controlplane_resource = printf "%s < %s(bootstrap controlplane-resource-overlay)" $debug_controlplane_resource $overlay -}}
      {{- tuple $controlplane_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- /* Apply overlay from infra provider */ -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "controlplane-resource-overlay" nil -}}
    {{- if $overlay }}
      {{- $debug_controlplane_resource = printf "%s < %s(infra controlplane-resource-overlay)" $debug_controlplane_resource $overlay -}}
      {{- tuple $controlplane_resource (tuple $overlay . $controlplane_def | include "safe-include" | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- /* Call post hook from bootstrap provider */ -}}
    {{- $hook := $provider_config.bootstrap | dig "controlplane" "post-controlplane-resource" nil -}}
    {{- if $hook -}}
      {{- $debug_controlplane_resource = printf "%s | %s(bootstrap post-controlplane-resource)" $debug_controlplane_resource $hook -}}
      {{- $_ := $controlplane_resource | include $hook -}}
    {{- end }}

---
# {{ $debug_controlplane_resource }}
{{ $controlplane_resource | toYaml }}

  {{- end }}

{{- end -}}
