{{- /*
  This template build specific overlays to apply to build the worker nodes from infra and bootstrap provided as parameter in case of managed clusters.

  A custom infra must provide a `xxx-infra-provider` named template which returns an object (please refer to README.md for more details)

  A custom bootstrap must provide a `xxx-bootstrap-cp-provider` named template which returns an object (please refer to README.md for more details)
*/ -}}
{{- define "machinepool-providers" -}}

{{- $infra := include (printf "%s-infra-provider" .infra_provider) . | fromYaml -}}
{{- $bootstrap := include (printf "%s-bootstrap-cp-provider" .bootstrap_provider) . | fromYaml -}}

{{- $_ := required (printf "The infra machinepool overlay must provide x-machinepool resource kind using `machinepool-kind` property in `%s-infra-provider` named-template" .infra_provider) (index $infra "machinepool-kind") -}}

infra: {{- $infra | toYaml | nindent 2 }}
bootstrap: {{- $bootstrap | toYaml | nindent 2 }}

{{- end -}}


{{- /*

  This template serves as a starting point for generating CAPI (Cluster API) resources specific
  to MachinePools of a Kubernetes cluster.

  It takes into account overlays from both the underlying infrastructure and the bootstrap process
  when constructing these resources in sequence:
  - `machinepool_def`: used as context to build other objects
  - `additional_resources`
  - `config_resource`
  - `machinepool_resource`
  - `x_machinepool_resource`

*/ -}}
{{- define "machinepools" -}}
  {{- $envAll := . -}}

  {{- if and $envAll.Values.machine_pools
             (tuple $envAll "base" | include "in-resource-groups") -}}

    {{- $provider_config := include "machinepool-providers" $envAll.Values.capi_providers | fromYaml -}}

    {{- range $machine_pool_name, $machine_pool_specs := $envAll.Values.machine_pools -}}

      {{- /*********** Finalize the definition of the machine_pools.X
      item by merging the machine_pool_default */ -}}
      {{- $machinepool_def := omit (deepCopy ($envAll.Values.machine_pool_default | default dict)) "additional_commands" -}}{{/* special case for "additional_commands" because that one is merged separately below */}}
      {{- tuple $machinepool_def $machine_pool_specs | include "power-merge" -}}
      {{- $_ := set $machinepool_def "machinepool_name" $machine_pool_name -}}
      {{- $debug_machinepool_def := printf "machinepool_def (%s) = machine_pool_default + ..." $machine_pool_name -}}

      {{/*********** Prepare complete labels used in generated object */}}
      {{- $_ := set $machinepool_def "labels" (dict "sylva/mp-name" $machine_pool_name) -}}
      {{- $_ := mergeOverwrite $machinepool_def.labels (deepCopy ($machinepool_def | dig "metadata" "labels" dict)) -}}
      {{- $_ := mergeOverwrite $machinepool_def.labels (include "sylva-capi-cluster.labels" $envAll | fromYaml) -}}

      {{/*********** Set the default machine_pools.X.infra_provider, if not specifically defined */}}
      {{- if not ($machinepool_def.infra_provider) -}}
        {{- $_ := set $machinepool_def "infra_provider" $envAll.Values.capi_providers.infra_provider -}}
      {{- end -}}

      {{- /*********** Set the default machine_pools.X.kubelet_extra_args to empty dict, if not specifically defined */ -}}
      {{- if not ($machinepool_def.kubelet_extra_args) -}}
        {{- $_ := set $machinepool_def "kubelet_extra_args" (dict) -}}
      {{- end -}}

      {{- /*********** Merge append the machine_pools.X.additional_commands with machine_pool_default.additional_commands */ -}}
      {{- $machine_pool_additional_commands := deepCopy ($envAll.Values.machine_pool_default | default dict | dig "additional_commands" nil | default dict) -}}
      {{- if $machinepool_def.additional_commands }}
        {{- /* TODO : we should use power-merge but there is an impact in values files */ -}}
        {{- tuple $machine_pool_additional_commands $machinepool_def.additional_commands | include "merge-append" -}}
      {{- end -}}
      {{- $_ := set $machinepool_def "additional_commands" $machine_pool_additional_commands -}}

      {{- /*********** Overwrite machinepool_def regarding the infrastructure using templates provided as parameter */ -}}
      {{- $overlay := $provider_config.infra | dig "machinepool" "machinepool-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinepool_def = printf "%s < %s(infra machinepool-def-overlay)" $debug_machinepool_def $overlay -}}
        {{- tuple $machinepool_def (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- /*********** Overwrite machinepool_def regarding the bootstrap using templates provided as parameter */ -}}
      {{- $overlay := $provider_config.bootstrap | dig "machinepool" "machinepool-def-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinepool_def = printf "%s < %s(bootstrap machinepool-def-overlay)" $debug_machinepool_def $overlay -}}
        {{- tuple $machinepool_def (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end }}


      {{- $_ := index $provider_config.infra "machinepool-kind" | set $machinepool_def "machinepool_resource_kind" -}}
      {{- $_ := printf "%s-%s" $envAll.Values.name $machine_pool_name | set $machinepool_def "machinepool_resource_name" -}}

      {{- if hasKey $provider_config.bootstrap "config-kind" -}}
        {{- $_ := index $provider_config.bootstrap "config-kind" | set $machinepool_def "config_resource_kind" -}}
      {{- end -}}

# {{ $debug_machinepool_def }} : {{ $machinepool_def | toJson }}

      {{- $addition_resources_template := $provider_config.infra | dig "machinepool" "additional-resources" nil -}}
      {{- if $addition_resources_template }}
        {{- $_ := set $machinepool_def "debug" (printf "+ %s(infra additional-resources)" $addition_resources_template) }}
{{ tuple $envAll $machinepool_def | include $addition_resources_template }}
      {{- end -}}

      {{- $addition_resources_template := $provider_config.bootstrap | dig "machinepool" "additional-resources" nil }}
      {{- if $addition_resources_template }}
        {{- $_ := set $machinepool_def "debug" (printf "+ %s(bootstrap additional-resources)" $addition_resources_template) }}
{{ tuple $envAll $machinepool_def | include $addition_resources_template }}
      {{- end -}}


      {{- /* Init XMachinePool resource */ -}}
      {{- $x_machinepool_resource := tuple $envAll $machinepool_def | include "XMachinePoolResourceBase" | fromYaml -}}
      {{- $debug_x_machinepool_resource := "x_machinepool_resource = XMachinePoolResourceBase" -}}

      {{- /* Apply overlay from infra provider */ -}}
      {{- $overlay := $provider_config.infra | dig "machinepool" "x-machinepool-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_x_machinepool_resource = printf "%s < %s(infra x-machinepool-resource-overlay)" $debug_x_machinepool_resource $overlay -}}
        {{- tuple $x_machinepool_resource (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}


      {{- /* Build the Config resource if kind is provided by the bootstrap */ -}}
      {{- if hasKey $machinepool_def "config_resource_kind" -}}

        {{/* Init Config resource */}}
        {{- $config_resource := tuple $envAll $machinepool_def | include "ConfigResourceBase" | fromYaml -}}
        {{- $debug_config_resource := "config_resource = ConfigResourceBase" -}}

        {{- /* Apply overlay from bootstrap provider */ -}}
        {{- $overlay := $provider_config.bootstrap | dig "machinepool" "config-resource-overlay" nil -}}
        {{- if $overlay -}}
          {{- $debug_config_resource = printf "%s < %s(bootstrap config-resource-overlay)" $debug_config_resource $overlay -}}
          {{- tuple $config_resource (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
        {{- end -}}

        {{- /* Apply overlay from infra provider */ -}}
        {{- $overlay := $provider_config.infra | dig "machinepool" "config-resource-overlay" nil -}}
        {{- if $overlay -}}
          {{- $debug_config_resource = printf "%s < %s(infra config-resource-overlay)" $debug_config_resource $overlay -}}
          {{- tuple $config_resource (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
        {{- end -}}

        {{- /* Call post hook from bootstrap provider */ -}}
        {{- $hook := $provider_config.bootstrap | dig "machinepool" "post-config-resource" nil -}}
        {{- if $hook -}}
          {{- $debug_config_resource = printf "%s | %s(bootstrap post-config-resource)" $debug_config_resource $hook -}}
          {{- $_ := $config_resource | include $hook -}}
        {{- end -}}

        {{- $_ := set $config_resource.metadata "name" (printf "%s-%s-%s" $envAll.Values.name $machine_pool_name ($config_resource | dig "spec" "template" "spec" dict | toYaml | sha1sum | trunc 10)) -}}
        {{- $_ := set $machinepool_def "config_resource_name" $config_resource.metadata.name }}

---
# {{ $debug_config_resource }}
{{ $config_resource | toYaml }}

      {{- end -}}


      {{/* Init MachinePool resource */}}
      {{- $machinepool_resource := tuple $envAll $machinepool_def | include "MachinePoolResourceBase" | fromYaml -}}
      {{- tuple $machinepool_resource.spec ($machinepool_def.machine_pool_spec | default dict) | include "power-merge" }}
      {{- $debug_machinepool_resource := "machinepool_resource = MachinePoolResourceBase + machinepool_def.machine_pool_spec" -}}

      {{- /* Apply overlay from infra provider */ -}}
      {{- $overlay := $provider_config.infra | dig "machinepool" "machinepool-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinepool_resource = printf "%s < %s(infra machinepool-resource-overlay)" $debug_machinepool_resource $overlay -}}
        {{- tuple $machinepool_resource (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end -}}

      {{- /* Apply overlay from bootstrap provider */ -}}
      {{- $overlay := $provider_config.bootstrap | dig "machinepool" "machinepool-resource-overlay" nil -}}
      {{- if $overlay -}}
        {{- $debug_machinepool_resource = printf "%s < %s(bootstrap machinepool-resource-overlay)" $debug_machinepool_resource $overlay -}}
        {{- tuple $machinepool_resource (tuple $overlay $envAll $machinepool_def | include "safe-include" | fromYaml) | include "power-merge" -}}
      {{- end }}

---
# {{ $debug_machinepool_resource }}
{{ $machinepool_resource | toYaml }}

---
# {{ $debug_x_machinepool_resource }}
{{ $x_machinepool_resource | toYaml }}


    {{- end -}}
  {{- end -}}

{{- end -}}
