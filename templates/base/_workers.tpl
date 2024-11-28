{{- define "machinedeployment-providers" -}}

{{- include (printf "%s-machinedeployment-infra-provider" .infra_provider) . }}
{{ include (printf "%s-machinedeployment-bootstrap-provider" .bootstrap_provider) . -}}

{{- end -}}


{{- define "scc-base.workers" -}}
  {{- $envAll := . }}

  {{- $provider_config := include "machinedeployment-providers" $envAll.Values.capi_providers | fromYaml -}}

  {{- if tuple $envAll "base" | include "in-resource-groups" }}
    {{- range $machine_deployment_name, $machine_deployment_specs := $envAll.Values.machine_deployments }}

      {{/*********** Finalize the definition of the machine_deployments.X
      item by merging the machine_deployment_default */}}
      {{- $machine_deployment_def := dict -}}
      {{- $machine_deployment_def := deepCopy ($envAll.Values.machine_deployment_default | default dict) -}}
      {{- $machine_deployment_def := mergeOverwrite $machine_deployment_def $machine_deployment_specs -}}

      {{/*********** Prepare complete labels used in generated object */}}
      {{- $labels := dict "sylva/md-name" $machine_deployment_name -}}
      {{- $_ := mergeOverwrite $labels (deepCopy ($machine_deployment_def | dig "metadata" "labels" dict)) -}}
      {{- $_ := mergeOverwrite $labels (include "sylva-capi-cluster.labels" $envAll | fromYaml) -}}

      {{/*********** Set the default machine_deployments.X.infra_provider, if not specifically defined */}}
      {{ if not ($machine_deployment_def.infra_provider) }}
      {{- $_ := set $machine_deployment_def "infra_provider" $envAll.Values.capi_providers.infra_provider -}}
      {{ end }}

      {{/*********** Set the default machine_deployments.X.kubelet_extra_args to empty dict, if not specifically defined */}}
      {{ if not ($machine_deployment_def.kubelet_extra_args) }}
      {{- $_ := set $machine_deployment_def "kubelet_extra_args" (dict) -}}
      {{ end }}

      {{/*********** Merge append the machine_deployments.X.additional_commands with machine_deployment_default.additional_commands */}}
      {{- $machine_deployment_additional_commands := deepCopy ($envAll.Values.machine_deployment_default.additional_commands | default dict) -}}
      {{- if $machine_deployment_def.additional_commands }}
        {{- tuple $machine_deployment_additional_commands $machine_deployment_def.additional_commands | include "merge-append" }}
      {{- end }}
      {{- $_ := set $machine_deployment_def "additional_commands" $machine_deployment_additional_commands -}}

      {{/*********** Overwrite machine_deployment_def regarding the infrastructure using templates provided as parameter */}}
      {{- $overwrite_template := $provider_config | dig "machine-deployment-def" nil -}}
      {{- if $overwrite_template -}}
        {{- $overwrite := tuple $envAll $machine_deployment_name $machine_deployment_def $labels | include $overwrite_template | fromJson -}}
        {{- $machine_deployment_def := index $overwrite "machine-deployment-def" -}}
        {{- range $additional_resource := index $overwrite "additional-resources" -}}
          {{- $additional_resource | toYaml -}}
        {{- end -}}
      {{- end -}}

      {{/*********** Overwrite machine_deployment_def regarding the bootstrap using templates provided as parameter */}}
      {{- $overwrite_template := $provider_config | dig "machine-deployment-def" nil -}}
      {{- if $overwrite_template -}}
        {{- $overwrite := tuple $envAll $machine_deployment_name $machine_deployment_def $labels | include $overwrite_template | fromJson -}}
        {{- $machine_deployment_def := index $overwrite "machine-deployment-def" -}}
        {{- range $additional_resource := index $overwrite "additional-resources" -}}
          {{- $additional_resource | toYaml -}}
        {{- end -}}
      {{- end -}}

      {{- $config_template_resource_template_spec := tuple $envAll $machine_deployment_name $machine_deployment_def | include (index $provider_config "config-template-spec") }}
      {{- $config_template_resource_name := printf "%s-%s-%s" $envAll.Values.name $machine_deployment_name ($config_template_resource_template_spec | sha1sum | trunc 10) }}
      {{- $config_template_resource_kind := index $provider_config "config-template-kind" -}}

      {{- $machine_template_resource_kind := index $provider_config "machine-template-kind" -}}
      {{- $machine_template_resource_template_spec := tuple $envAll $machine_deployment_name $machine_deployment_def | include (index $provider_config "machine-template-spec") -}}
      {{- $machine_template_resource_template_spec_for_name := $machine_template_resource_template_spec -}}
      {{- $machine_template_resource_name_overwrite := $provider_config | dig "machine-template-name-overwrite" nil -}}
      {{- if $machine_template_resource_name_overwrite -}}
        {{- $machine_template_resource_template_spec_for_name := $machine_template_resource_template_spec_for_name | include $machine_template_resource_name_overwrite -}}
      {{- end -}}
      {{- $machine_template_resource_name := printf "%s-md-%s-%s" $envAll.Values.name $machine_deployment_name ($machine_template_resource_template_spec_for_name | sha1sum | trunc 10) }}

---
apiVersion: {{ include "getApiVersion" "MachineDeployment" }}
kind: MachineDeployment
metadata:
  name: {{ $envAll.Values.name }}-{{ $machine_deployment_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
{{ $labels | toYaml | indent 4 }}
  annotations: {{ $machine_deployment_def | dig "metadata" "annotations" dict | toYaml | nindent 4 }}
  {{ $baseSpec :=  tuple $envAll $machine_deployment_name $machine_deployment_def $config_template_resource_kind $config_template_resource_name $machine_template_resource_kind $machine_template_resource_name | include "MachineDeploymentSpec" | indent 0 | fromYaml }}
  {{ $finalSpecs := mergeOverwrite $baseSpec ($machine_deployment_def.machine_deployment_spec | default dict) }}
spec: {{ $finalSpecs | toYaml | nindent 2 }}

{{/*********** Implement mixed CP & MD infra providers trick, if the two differ, by creating
another XCluster of the $machine_deployment_def.infra_provider type (DockerCluster/OpenStackCluster/VSphereCluster/Metal3Cluster)
on top of the XCluster of the $envAll.Values.capi_providers.infra_provider type, created in templates/cluster.yaml,
both owned by one common Cluster.cluster.x-k8s.io resource */}}
{{ if not (eq $machine_deployment_def.infra_provider $envAll.Values.capi_providers.infra_provider) }}
  {{- $cluster_resource_kind := $provider_config | dig "cluster-kind" nil -}}
  {{- $cluster_resource_spec_template := $provider_config | dig "cluster-spec" nil -}}
  {{- if and $cluster_resource_kind $cluster_resource_spec_template -}}
---
apiVersion: {{ include "getApiVersion" $cluster_resource_kind }}
kind: {{ $cluster_resource_kind }}
metadata:
  name: {{ $envAll.Values.name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels: {{ $labels | toYaml | nindent 4 }}
spec:  {{- tuple $envAll $machine_deployment_name $machine_deployment_def | include $cluster_resource_spec_template | nindent 2 }}
  {{- end -}}
{{ end }}

---
apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
kind: {{ $machine_template_resource_kind }}
metadata:
  name: {{ $machine_template_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    role: worker
{{ $labels | toYaml | indent 4 }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ $machine_template_resource_template_spec | indent 6 }}

---
apiVersion: {{ include "getApiVersion" $config_template_resource_kind }}
kind: {{ $config_template_resource_kind }}
metadata:
  name: {{ $config_template_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels: {{ $labels | toYaml | nindent 4 }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec: {{- $config_template_resource_template_spec | nindent 6 }}

    {{- end -}}
  {{- end -}}

{{- end -}}
