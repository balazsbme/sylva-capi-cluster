{{ define "MachinePoolSpec" }}
{{- $envAll := index . 0 -}}
{{- $machine_pool_def := index . 1 -}}
{{- $config_template_resource_kind := index . 2 -}}
{{- $config_template_resource_name := index . 3 -}}
{{- $machine_pool_name := index . 4 -}}
clusterName: {{ $envAll.Values.name }}
replicas: {{ $machine_pool_def.replicas }}
selector:
  matchLabels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
template:
  metadata:
  labels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
  spec:
    bootstrap:
      configRef:
        apiVersion: {{ $envAll.Values.apiVersions.EKSConfig }}
        kind: {{ $config_template_resource_kind }}
        name: {{ $config_template_resource_name }}
      #dataSecretName: "worker-private-efficient"
    clusterName: {{ $envAll.Values.name }}
    infrastructureRef:
      apiVersion: {{ $envAll.Values.apiVersions.AWSMachinePool }}
      kind: AWSMachinePool
      # name: {{ $envAll.Values.name }}-md-{{ $machine_pool_name }}-{{ tuple $envAll $machine_pool_name $machine_pool_def | include "AWSMachinePoolSpec-MD" | sha1sum | trunc 10 }}
      name: worker-private-efficient
{{ end }}