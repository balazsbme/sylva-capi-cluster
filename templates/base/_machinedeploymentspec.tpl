{{ define "MachineDeploymentSpec" }}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_name := index . 1 -}}
{{- $machine_deployment_def := index . 2 -}}
{{- $config_template_resource_kind := index . 3 -}}
{{- $config_template_resource_name := index . 4 -}}
{{- $machine_template_resource_kind := index . 5 -}}
{{- $machine_template_resource_name := index . 6 -}}

clusterName: {{ $envAll.Values.name }}
replicas: {{ $machine_deployment_def.replicas }}
selector:
  matchLabels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
template:
  metadata:
    labels:
      cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
  spec:
    nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
    version: >-
      {{ $envAll.Values.k8s_version }}
    clusterName: {{ $envAll.Values.name }}
    bootstrap:
      configRef:
        apiVersion: {{ include "getApiVersion" $config_template_resource_kind }}
        kind: {{ $config_template_resource_kind }}
        name: {{ $config_template_resource_name }}
    infrastructureRef:
      apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
      kind: {{ $machine_template_resource_kind }}
      name: {{ $machine_template_resource_name }}

{{- end }}
