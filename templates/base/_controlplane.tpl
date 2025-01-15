{{- define "controlplane-providers" -}}

{{- $infra := include (printf "%s-infra-provider" .infra_provider) . | fromYaml -}}
{{- $bootstrap := include (printf "%s-bootstrap-provider" .bootstrap_provider) . | fromYaml -}}

{{- $_ := required (printf "The infra controlplane overlay must provide x-cluster resource kind using `cluster-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "cluster-kind") -}}
{{- $_ := required (printf "The infra controlplane overlay must provide x-machinetemplate resource kind using `machinetemplate-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "machinetemplate-kind") -}}

{{- $_ := required (printf "The infra controlplane overlay must provide x-controlplane resource kind using `controlplane-kind` property in `%s-bootstrap-provider` named-template" .bootstrap_provider) (index $bootstrap "controlplane-kind") -}}

infra: {{- $infra | toYaml | nindent 2 }}
bootstrap: {{- $bootstrap | toYaml | nindent 2 }}

{{- end -}}

{{- define "controlplane" -}}
  {{- $provider_config := include "controlplane-providers" .Values.capi_providers | fromYaml -}}

  {{- $controlplane_def := deepCopy .Values.capi_providers -}}
  {{- $controlplane_def := mergeOverwrite $controlplane_def .Values.control_plane -}}
  {{- $_ := set $controlplane_def "control_plane_replicas" .Values.control_plane_replicas -}}

  {{- /*********** Prepare complete labels used in generated object */ -}}
  {{- $_ := set $controlplane_def "labels" dict -}}
  {{- $_ := mergeOverwrite $controlplane_def.labels (deepCopy ($controlplane_def | dig "metadata" "labels" dict)) -}}
  {{- $_ := mergeOverwrite $controlplane_def.labels (include "sylva-capi-cluster.labels" . | fromYaml) -}}

  {{- /*********** Merge append the control_plane.additional_commands with additional_commands */ -}}
  {{- $control_plane_additional_commands := deepCopy (.Values.additional_commands | default dict) -}}
  {{- if .Values.control_plane.additional_commands }}
    {{- tuple $control_plane_additional_commands .Values.control_plane.additional_commands | include "merge-append" }}
  {{- end }}
  {{- $_ := set $controlplane_def "additional_commands" $control_plane_additional_commands -}}

  {{- /*********** Overwrite controlplane_def regarding the infrastructure using templates provided as parameter */ -}}
  {{- $overlay := $provider_config.infra | dig "controlplane" "controlplane-def-overlay" nil -}}
  {{- if $overlay -}}
    {{- tuple $controlplane_def (include $overlay (tuple . $controlplane_def) | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- /*********** Overwrite controlplane_def regarding the bootstrap using templates provided as parameter */ -}}
  {{- $overlay := $provider_config.bootstrap | dig "controlplane" "controlplane-def-overlay" nil -}}
  {{- if $overlay -}}
    {{- tuple $controlplane_def (include $overlay (tuple . $controlplane_def) | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- $_ := index $provider_config.infra "cluster-kind" | set $controlplane_def "cluster_resource_kind" -}}
  {{- $_ := .Values.name | set $controlplane_def "cluster_resource_name" -}}

  {{- $_ := index $provider_config.infra "machinetemplate-kind" | set $controlplane_def "machinetemplate_resource_kind" -}}

  {{- $_ := index $provider_config.bootstrap "controlplane-kind" | set $controlplane_def "controlplane_resource_kind" -}}
  {{- $_ := printf "%s-control-plane" .Values.name | set $controlplane_def "controlplane_resource_name" -}}


  {{- if (tuple . "cluster-resource" | include "in-resource-groups") -}}

    {{- $cluster_resource := tuple . $controlplane_def | include "ClusterResourceBase" | fromYaml -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $cluster_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $cluster_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end }}

---
{{ $cluster_resource | toYaml }}
  {{- end -}}

  {{- if tuple . "base" | include "in-resource-groups" }}

    {{- $x_cluster_resource := tuple . $controlplane_def | include "XClusterResourceBase" | fromYaml -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "x-cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $x_cluster_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "x-cluster-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $x_cluster_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end }}

---
{{ $x_cluster_resource | toYaml }}

    {{- $addition_resources_template := $provider_config.infra | dig "controlplane" "additional-resources" nil -}}
    {{- if $addition_resources_template }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
    {{- end -}}

    {{- $addition_resources_template := $provider_config.bootstrap | dig "controlplane" "additional-resources" nil -}}
    {{- if $addition_resources_template }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
    {{- end -}}


    {{- $machinetemplate_resource := tuple . $controlplane_def | include "MachineTemplateResourceBase-CP" | fromYaml -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "machinetemplate-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $machinetemplate_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource.spec -}}
    {{- $machinetemplate_name_spec_preprocess := $provider_config.infra | dig "controlplane" "machinetemplate-name-spec-preprocess" nil -}}
    {{- if $machinetemplate_name_spec_preprocess -}}
      {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource_spec_for_name | include $machinetemplate_name_spec_preprocess -}}
    {{- end -}}
    {{- $_ := set $machinetemplate_resource.metadata "name" (printf "%s-cp-%s" .Values.name ($machinetemplate_resource_spec_for_name | toYaml | sha1sum | trunc 10)) }}
    {{- $_ := set $controlplane_def "machinetemplate_resource_name" $machinetemplate_resource.metadata.name }}

---
{{ $machinetemplate_resource | toYaml }}


    {{- $controlplane_resource := tuple . $controlplane_def | include "ControlPlaneResourceBase" | fromYaml }}

    {{- $overlay := $provider_config.bootstrap | dig "controlplane" "controlplane-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $controlplane_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $overlay := $provider_config.infra | dig "controlplane" "controlplane-resource-overlay" nil -}}
    {{- if $overlay -}}
      {{- tuple $controlplane_resource (tuple . $controlplane_def | include $overlay | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $hook := $provider_config.bootstrap | dig "controlplane" "post-controlplane-resource" nil -}}
    {{- if $hook -}}
      {{- $_ := $controlplane_resource | include $hook -}}
    {{- end }}

---
{{ $controlplane_resource | toYaml }}

  {{- end }}

{{ include "delete-hook" . -}}

{{ include "pre-delete-hook" . -}}

{{- end -}}
