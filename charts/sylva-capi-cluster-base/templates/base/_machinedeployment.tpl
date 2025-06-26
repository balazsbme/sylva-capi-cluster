{{- /*
  This template build specific overlays to apply to build the worker nodes from infra and bootstrap provided as parameter.

  A custom infra must provide a `xxx-infra-provider` named template which returns an object (please refer to README.md for more details)

  A custom bootstrap must provide a `xxx-bootstrap-cp-provider` named template which returns an object (please refer to README.md for more details)
*/ -}}
{{- define "machinedeployment-providers" -}}

{{- $infra := include (printf "%s-infra-provider" .infra_provider) . | fromYaml -}}
{{- $bootstrap := include (printf "%s-bootstrap-cp-provider" .bootstrap_provider) . | fromYaml -}}

{{- $_ := required (printf "The infra machinedeployment overlay must provide x-machinetemplate resource kind using `machinetemplate-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "machinetemplate-kind") -}}
{{- $_ := required (printf "The bootstrap machinedeployment overlay must provide x-configtemplate resource kind using `configtemplate-kind` property in `%s-bootstrap-cp-provider` named-template" .bootstrap_provider) (index $bootstrap "configtemplate-kind") -}}

infra: {{- $infra | toYaml | nindent 2 }}
bootstrap: {{- $bootstrap | toYaml | nindent 2 }}

{{- end -}}


{{- /*

  This template serves as a starting point for generating CAPI (Cluster API) resources specific
  to the worker nodes of a Kubernetes cluster.

  It takes into account overlays from both the underlying infrastructure and the bootstrap process
  when constructing these resources in sequence:
  - `machinedeployment_def`: used as context to build other objects
  - `additional_resources`
  - `machinedeployment_resource`
  - `x_cluster_resource`: if the targeted infrastructure is not the same as the control plane one
  - `machinetemplate_resource`
  - `configtemplate_resource`

*/ -}}
{{- define "machinedeployments" -}}
  {{- $envAll := . }}

  {{- $provider_config := include "machinedeployment-providers" $envAll.Values.capi_providers | fromYaml -}}

  {{- if tuple $envAll "base" | include "in-resource-groups" }}
    {{- range $machine_deployment_name, $machine_deployment_specs := $envAll.Values.machine_deployments }}

      {{/*********** Finalize the definition of the machine_deployments.X
      item by merging the machine_deployment_default */}}
      {{- $machinedeployment_def := omit (deepCopy ($envAll.Values.machine_deployment_default | default dict)) "additional_commands" -}}{{/* special case for "additional_commands" because that one is merged separately below */}}
      {{- tuple $machinedeployment_def $machine_deployment_specs | include "power-merge" -}}
      {{- $_ := set $machinedeployment_def "machinedeployment_name" $machine_deployment_name -}}
      {{- $debug_machinedeployment_def := printf "machinedeployment_def (%s) = machine_deployment_default + ..." $machine_deployment_name -}}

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
      {{/*********** We add the /etc overlay as the last command before starting kubernetes, if we do it later it might break some pods using hostpaths on /etc  */}}
      {{- $_ := set $machine_deployment_additional_commands "pre_bootstrap_commands" (append $machine_deployment_additional_commands.pre_bootstrap_commands (include "shell-etc-overlay-mount" .)) -}}
      {{- $_ := set $machinedeployment_def "additional_commands" $machine_deployment_additional_commands -}}

      {{/*********** Overwrite machinedeployment_def regarding the infrastructure using templates provided as parameter */}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinedeployment-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinedeployment_def = printf "%s < %s(infra machinedeployment-def-overlay)" $debug_machinedeployment_def $overlay -}}
        {{- tuple $machinedeployment_def (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{/*********** Overwrite machinedeployment_def regarding the bootstrap using templates provided as parameter */}}
      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "machinedeployment-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinedeployment_def = printf "%s < %s(bootstrap machinedeployment-def-overlay)" $debug_machinedeployment_def $overlay -}}
        {{- tuple $machinedeployment_def (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- $_ := index $provider_config.infra "machinetemplate-kind" | set $machinedeployment_def "machinetemplate_resource_kind" -}}

      {{- $_ := index $provider_config.bootstrap "configtemplate-kind" | set $machinedeployment_def "configtemplate_resource_kind" -}}

# {{ $debug_machinedeployment_def }} : {{ $machinedeployment_def | toJson }}

      {{- $addition_resources_template := $provider_config.infra | dig "machinedeployment" "additional-resources" nil }}
      {{- if $addition_resources_template }}
        {{- $_ := set $machinedeployment_def "debug" (printf "+ %s(infra additional-resources)" $addition_resources_template) }}
{{ tuple $envAll $machinedeployment_def | include $addition_resources_template }}
      {{- end -}}

      {{- $addition_resources_template := $provider_config.bootstrap | dig "machinedeployment" "additional-resources" nil }}
      {{- if $addition_resources_template }}
        {{- $_ := set $machinedeployment_def "debug" (printf "+ %s(bootstrap additional-resources)" $addition_resources_template) }}
{{ tuple $envAll $machinedeployment_def | include $addition_resources_template }}
      {{- end -}}


      {{- /* Init MachineTemplate resource */ -}}
      {{- $machinetemplate_resource := tuple $envAll $machinedeployment_def | include "MachineTemplateResourceBase-MD" | fromYaml -}}
      {{- $debug_machinetemplate_resource := "machinetemplate_resource = MachineTemplateResourceBase-MD" -}}

      {{- /* Apply overlay from infra provider */ -}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinetemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinetemplate_resource = printf "%s < %s(infra machinetemplate-resource-overlay)" $debug_machinetemplate_resource $overlay -}}
        {{- tuple $machinetemplate_resource (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- /* Compute MachineTemplate resource name */ -}}
      {{- $machinetemplate_resource_spec_for_name := $machinetemplate_resource.spec -}}
      {{- $machinetemplate_name_spec_preprocess := $provider_config.infra | dig "machinedeployment" "machinetemplate-name-spec-preprocess" nil -}}
      {{- if $machinetemplate_name_spec_preprocess -}}
        {{- $machinetemplate_resource_spec_for_name = $machinetemplate_resource_spec_for_name | include $machinetemplate_name_spec_preprocess -}}
      {{- end -}}
      {{- $_ := set $machinetemplate_resource.metadata "name" (printf "%s-md-%s-%s" $envAll.Values.name $machinedeployment_def.machinedeployment_name ($machinetemplate_resource_spec_for_name | toYaml | sha1sum | trunc 10)) }}
      {{- $_ := set $machinedeployment_def "machinetemplate_resource_name" $machinetemplate_resource.metadata.name -}}


      {{/* Init ConfigTemplate resource */}}
      {{- $configtemplate_resource := tuple $envAll $machinedeployment_def | include "ConfigTemplateResourceBase" | fromYaml -}}
      {{- $debug_configtemplate_resource := "configtemplate_resource = ConfigTemplateResourceBase" -}}

      {{- /* Apply overlay from bootstrap provider */ -}}
      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "configtemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_configtemplate_resource = printf "%s < %s(bootstrap configtemplate-resource-overlay)" $debug_configtemplate_resource $overlay -}}
        {{- tuple $configtemplate_resource (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- /* Apply overlay from infra provider */ -}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "configtemplate-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_configtemplate_resource = printf "%s < %s(infra configtemplate-resource-overlay)" $debug_configtemplate_resource $overlay -}}
        {{- tuple $configtemplate_resource (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end }}

      {{- /* Call post hook from bootstrap provider */ -}}
      {{- $hook := $provider_config.bootstrap | dig "machinedeployment" "post-configtemplate-resource" nil -}}
      {{- if $hook -}}
        {{- $debug_configtemplate_resource = printf "%s | %s(bootstrap post-configtemplate-resource)" $debug_configtemplate_resource $hook -}}
        {{- $_ := $configtemplate_resource | include $hook -}}
      {{- end }}

      {{- $_ := set $configtemplate_resource.metadata "name" (printf "%s-%s-%s" $envAll.Values.name $machine_deployment_name ($configtemplate_resource | dig "spec" "template" "spec" dict | toYaml | sha1sum | trunc 10)) }}
      {{- $_ := set $machinedeployment_def "configtemplate_resource_name" $configtemplate_resource.metadata.name -}}


      {{/* Init MachineDeployment resource */}}
      {{- $machinedeployment_resource := tuple $envAll $machinedeployment_def | include "MachineDeploymentResourceBase" | fromYaml -}}
      {{- tuple $machinedeployment_resource.spec ($machinedeployment_def.machine_deployment_spec | default dict) | include "power-merge" }}
      {{- $debug_machinedeployment_resource := "machinedeployment_resource = MachineDeploymentResourceBase + machinedeployment_def.machine_deployment_spec" -}}

      {{- /* Apply overlay from infra provider */ -}}
      {{- $overlay := $provider_config.infra | dig "machinedeployment" "machinedeployment-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinedeployment_resource = printf "%s < %s(infra machinedeployment-resource-overlay)" $debug_machinedeployment_resource $overlay -}}
        {{- tuple $machinedeployment_resource (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- /* Apply overlay from bootstrap provider */ -}}
      {{- $overlay := $provider_config.bootstrap | dig "machinedeployment" "machinedeployment-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinedeployment_resource = printf "%s < %s(bootstrap machinedeployment-resource-overlay)" $debug_machinedeployment_resource $overlay -}}
        {{- tuple $machinedeployment_resource (tuple $overlay $envAll $machinedeployment_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end }}

---
# {{ $debug_machinedeployment_resource }}
{{ $machinedeployment_resource | toYaml }}

{{/*********** Implement mixed CP & MD infra providers trick, if the two differ, by creating
another XCluster of the $machinedeployment_def.infra_provider type (DockerCluster/OpenStackCluster/VSphereCluster/Metal3Cluster)
on top of the XCluster of the $envAll.Values.capi_providers.infra_provider type, created in templates/cluster.yaml,
both owned by one common Cluster.cluster.x-k8s.io resource */}}
{{ if not (eq $machinedeployment_def.infra_provider $envAll.Values.capi_providers.infra_provider) }}
  {{- $controlplane_def := dict -}}
  {{- $_ := index $provider_config.infra "cluster-kind" | set $controlplane_def "cluster_resource_kind" -}}
  {{- $_ := .Values.name | set $controlplane_def "cluster_resource_name" -}}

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

{{ end }}

---
# {{ $debug_machinetemplate_resource }}
{{ $machinetemplate_resource | toYaml }}

---
# {{ $debug_configtemplate_resource }}
{{ $configtemplate_resource | toYaml }}

    {{- end -}}
  {{- end -}}

{{- end -}}
