{{- define "MachinePoolSpec" }}
{{- $envAll := index . 0 -}}
{{- $machine_pool_def := index . 1 -}}
{{- $config_template_resource_kind := index . 2 -}}
{{- $config_template_resource_name := index . 3 -}}
{{- $machine_pool_name := index . 4 -}}
clusterName: {{ $envAll.Values.name }}
replicas: {{ $machine_pool_def.replicas }}
template:
  metadata:
    labels:
      cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
  spec:
    clusterName: {{ $envAll.Values.name }}
{{ if eq $machine_pool_def.infra_provider "capg" }}
    bootstrap:
      dataSecretName: ""
{{ end }}
    infrastructureRef:
      apiVersion: {{ index $envAll.Values.apiVersions $config_template_resource_kind }}
      kind: {{ $config_template_resource_kind }}
      name: {{ $config_template_resource_name }}

{{ end }}
 