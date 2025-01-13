{{- define "machinedeployment-providers" -}}

{{- $infra := include (printf "%s-infra-provider" .infra_provider) . | fromYaml -}}
{{- $bootstrap := include (printf "%s-bootstrap-provider" .bootstrap_provider) . | fromYaml -}}

{{- $_ := required (printf "The infra machinedeployment overlay must provide x-machinetemplate resource kind using `machinetemplate-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "machinetemplate-kind") -}}
{{- $_ := required (printf "The bootstrap machinedeployment overlay must provide x-configtemplate resource kind using `configtemplate-kind` property in `%s-bootstrap-provider` named-template" .bootstrap_provider) (index $bootstrap "configtemplate-kind") -}}

infra: {{- $infra | toYaml | nindent 2 }}
bootstrap: {{- $bootstrap | toYaml | nindent 2 }}

{{- end -}}


{{- define "machinedeployments" -}}
  {{- $envAll := . }}

  {{- $provider_config := include "machinedeployment-providers" $envAll.Values.capi_providers | fromYaml -}}

  {{- if tuple $envAll "base" | include "in-resource-groups" }}
    {{- range $machine_deployment_name, $machine_deployment_specs := $envAll.Values.machine_deployments }}

      {{/*********** Finalize the definition of the machine_deployments.X
      item by merging the machine_deployment_default */}}
      {{- $machinedeployment_def := dict -}}
      {{- tuple $machinedeployment_def (deepCopy ($envAll.Values.machine_deployment_default | default dict)) | include "power-merge" -}}
      {{- tuple $machinedeployment_def $machine_deployment_specs | include "power-merge" -}}
      {{- $_ := set $machinedeployment_def "machinedeployment_name" $machine_deployment_name -}}

      {{/*********** Prepare complete labels used in generated object */}}
      {{- $_ := set $machinedeployment_def "labels" (dict "sylva/md-name" $machine_deployment_name) -}}
      {{- $_ := mergeOverwrite $machinedeployment_def.labels (deepCopy ($machinedeployment_def | dig "metadata" "labels" dict)) -}}
      {{- $_ := mergeOverwrite $machinedeployment_def.labels (include "sylva-capi-cluster.labels" $envAll | fromYaml) -}}

      {{/*********** Set the default machine_deployments.X.infra_provider, if not specifically defined */}}
      {{ if not ($machinedeployment_def.infra_provider) }}
        {{- $_ := set $machinedeployment_def "infra_provider" $envAll.Values.capi_providers.infra_provider -}}
      {{ end }}

      {{/*********** Set the default machine_deployments.X.kubelet_extra_args to empty dict, if not specifically defined */}}
      {{ if not ($machinedeployment_def.kubelet_extra_args) }}
        {{- $_ := set $machinedeployment_def "kubelet_extra_args" (dict) -}}
      {{ end }}

      {{/*********** Merge append the machine_deployments.X.additional_commands with machine_deployment_default.additional_commands */}}
      {{- $machine_deployment_additional_commands := deepCopy ($envAll.Values.machine_deployment_default.additional_commands | default dict) -}}
      {{- if $machinedeployment_def.additional_commands }}
        {{/* TODO : we should use power-merge but there is an impact in values files */}}
        {{- tuple $machine_deployment_additional_commands $machinedeployment_def.additional_commands | include "merge-append" }}
      {{- end }}
      {{- $_ := set $machinedeployment_def "additional_commands" $machine_deployment_additional_commands -}}

      {{/*********** Overwrite machinedeployment_def regarding the infrastructure using templates provided as parameter */}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinedeployment-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $machinedeployment_def (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{/*********** Overwrite machinedeployment_def regarding the bootstrap using templates provided as parameter */}}
      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "machinedeployment-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $machinedeployment_def (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{/* TODO : move somewhere else (specific part for hack multi infra) */}}
      {{- $_ := index $provider_config.infra "cluster-kind" | set $machinedeployment_def "cluster_resource_kind" -}}
      {{- $_ := $envAll.Values.name | set $machinedeployment_def "cluster_resource_name" -}}

      {{- $_ := index $provider_config.infra "machinetemplate-kind" | set $machinedeployment_def "machinetemplate_resource_kind" -}}

      {{- $_ := index $provider_config.bootstrap "configtemplate-kind" | set $machinedeployment_def "configtemplate_resource_kind" -}}


      {{- $addition_resources_template := $provider_config.infra | dig "machinedeployment" "additional-resources" nil -}}
      {{- if $addition_resources_template }}
{{ tuple $envAll $machinedeployment_def | include $addition_resources_template }}
      {{- end -}}

      {{- $addition_resources_template := $provider_config.bootstrap | dig "machinedeployment" "additional-resources" nil -}}
      {{- if $addition_resources_template }}
{{ tuple $envAll $machinedeployment_def | include $addition_resources_template }}
      {{- end -}}


      {{- $machinetemplate_resource := tuple $envAll $machinedeployment_def | include "MachineTemplateResourceBase-MD" | fromYaml -}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinetemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $machinetemplate_resource (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource.spec -}}
      {{- $machinetemplate_name_spec_preprocess := $provider_config.infra | dig "machinedeployment" "machinetemplate-name-spec-preprocess" nil -}}
      {{- if $machinetemplate_name_spec_preprocess -}}
        {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource_spec_for_name | include $machinetemplate_name_spec_preprocess -}}
      {{- end -}}
      {{- $_ := set $machinetemplate_resource.metadata "name" (printf "%s-md-%s-%s" $envAll.Values.name $machinedeployment_def.machinedeployment_name ($machinetemplate_resource_spec_for_name | toYaml | sha1sum | trunc 10)) }}
      {{- $_ := set $machinedeployment_def "machinetemplate_resource_name" $machinetemplate_resource.metadata.name -}}


      {{/* Generate XConfigTemplate resource */}}
      {{- $configtemplate_resource := tuple $envAll $machinedeployment_def | include "ConfigTemplateResourceBase" | fromYaml -}}

      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "configtemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $configtemplate_resource (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end -}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "configtemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $configtemplate_resource (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end }}
      {{- $hook := $provider_config.bootstrap | dig "machinedeployment" "post-configtemplate-resource" nil -}}
      {{- if $hook -}}
        {{- $_ := $configtemplate_resource | include $hook -}}
      {{- end }}

      {{- $_ := set $configtemplate_resource.metadata "name" (printf "%s-%s-%s" $envAll.Values.name $machine_deployment_name ($configtemplate_resource | dig "spec" "template" "spec" dict | toYaml | sha1sum | trunc 10)) }}
      {{- $_ := set $machinedeployment_def "configtemplate_resource_name" $configtemplate_resource.metadata.name -}}


      {{- $machinedeployment_resource := tuple $envAll $machinedeployment_def | include "MachineDeploymentResourceBase" | fromYaml -}}
      {{- tuple $machinedeployment_resource.spec ($machinedeployment_def.machine_deployment_spec | default dict) | include "power-merge" }}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinedeployment-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $machinedeployment_resource (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end -}}
      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "machinedeployment-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- tuple $machinedeployment_resource (tuple $envAll $machinedeployment_def | include $overlay | fromYaml) | include "power-merge" -}}
      {{- end }}

---
{{ $machinedeployment_resource | toYaml }}

{{/*********** Implement mixed CP & MD infra providers trick, if the two differ, by creating
another XCluster of the $machinedeployment_def.infra_provider type (DockerCluster/OpenStackCluster/VSphereCluster/Metal3Cluster)
on top of the XCluster of the $envAll.Values.capi_providers.infra_provider type, created in templates/cluster.yaml,
both owned by one common Cluster.cluster.x-k8s.io resource */}}
{{ if not (eq $machinedeployment_def.infra_provider $envAll.Values.capi_providers.infra_provider) }}
  {{- $controlplane_def := dict -}}
  {{- $_ := index $provider_config.infra "cluster-kind" | set $controlplane_def "cluster_resource_kind" -}}
  {{- $_ := .Values.name | set $controlplane_def "cluster_resource_name" -}}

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

{{ end }}

---
{{ $machinetemplate_resource | toYaml }}

---
{{ $configtemplate_resource | toYaml }}

    {{- end -}}
  {{- end -}}

{{- end -}}
