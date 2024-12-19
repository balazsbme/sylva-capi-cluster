{{- define "controlplane-providers" -}}

infra:
{{- include (printf "%s-controlplane-infra-provider" .infra_provider) . | nindent 2 }}
bootstrap:
{{ include (printf "%s-controlplane-bootstrap-provider" .bootstrap_provider) . | nindent 2 -}}

{{- end -}}

{{- define "controlplane" -}}
  {{- $provider_config := include "controlplane-providers" .Values.capi_providers | fromYaml -}}

  {{- $controlplane_def := dict -}}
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
  {{- $hook := $provider_config.infra | dig "controlplane-def" nil -}}
  {{- if $hook -}}
    {{- tuple $controlplane_def (include $hook (tuple . $controlplane_def) | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- /*********** Overwrite controlplane_def regarding the bootstrap using templates provided as parameter */ -}}
  {{- $hook := $provider_config.bootstrap | dig "controlplane-def" nil -}}
  {{- if $hook -}}
    {{- tuple $controlplane_def (include $hook (tuple . $controlplane_def) | fromYaml) | include "power-merge" -}}
  {{- end -}}

  {{- $_ := index $provider_config.infra "cluster-kind" | set $controlplane_def "cluster_resource_kind" -}}
  {{- $_ := .Values.name | set $controlplane_def "cluster_resource_name" -}}

  {{- $_ := index $provider_config.infra "machinetemplate-kind" | set $controlplane_def "machinetemplate_resource_kind" -}}

  {{- $_ := index $provider_config.bootstrap "controlplane-kind" | set $controlplane_def "controlplane_resource_kind" -}}
  {{- $_ := printf "%s-control-plane" .Values.name | set $controlplane_def "controlplane_resource_name" -}}


  {{- if (tuple . "cluster-resource" | include "in-resource-groups") -}}

    {{- $cluster_resource := tuple . $controlplane_def | include "ClusterResourceBase" | fromYaml -}}
    {{- $hook := $provider_config.infra | dig "cluster-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $cluster_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $hook := $provider_config.bootstrap | dig "cluster-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $cluster_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end }}

---
{{ $cluster_resource | toYaml }}
  {{- end -}}

  {{- if tuple . "base" | include "in-resource-groups" }}

    {{- $x_cluster_resource := tuple . $controlplane_def | include "XClusterResourceBase" | fromYaml -}}
    {{- $hook := $provider_config.infra | dig "x-cluster-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $x_cluster_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $hook := $provider_config.bootstrap | dig "x-cluster-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $x_cluster_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end }}

---
{{ $x_cluster_resource | toYaml }}

    {{- $addition_resources_template := $provider_config.infra | dig "additional-resources" nil -}}
    {{- if $addition_resources_template }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
    {{- end -}}

    {{- $addition_resources_template := $provider_config.bootstrap | dig "additional-resources" nil -}}
    {{- if $addition_resources_template }}
{{ tuple . $controlplane_def | include $addition_resources_template }}
    {{- end -}}


    {{- $machinetemplate_resource := tuple . $controlplane_def | include "MachineTemplateResourceBase-CP" | fromYaml -}}
    {{- $hook := $provider_config.infra | dig "machinetemplate-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $machinetemplate_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end -}}

    {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource.spec -}}
    {{- $machinetemplate_resource_name_prehook := $provider_config.infra | dig "machinetemplate-name-prehook" nil -}}
    {{- if $machinetemplate_resource_name_prehook -}}
      {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource_spec_for_name | include $machinetemplate_resource_name_prehook -}}
    {{- end -}}
    {{- $_ := set $machinetemplate_resource.metadata "name" (printf "%s-cp-%s" .Values.name ($machinetemplate_resource_spec_for_name | toYaml | sha1sum | trunc 10)) }}
    {{- $_ := set $controlplane_def "machinetemplate_resource_name" $machinetemplate_resource.metadata.name }}

---
{{ $machinetemplate_resource | toYaml }}


    {{- $controlplane_resource := tuple . $controlplane_def | include "ControlPlaneResourceBase" | fromYaml }}

    {{- $hook := $provider_config.bootstrap | dig "controlplane-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $controlplane_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $hook := $provider_config.infra | dig "controlplane-resource" nil -}}
    {{- if $hook -}}
      {{- tuple $controlplane_resource (tuple . $controlplane_def | include $hook | fromYaml) | include "power-merge" -}}
    {{- end -}}
    {{- $hook := $provider_config.bootstrap | dig "post-controlplane-resource" nil -}}
    {{- if $hook -}}
      {{- $_ := $controlplane_resource | include $hook -}}
    {{- end }}

---
{{ $controlplane_resource | toYaml }}

  {{- end -}}

{{- end -}}
