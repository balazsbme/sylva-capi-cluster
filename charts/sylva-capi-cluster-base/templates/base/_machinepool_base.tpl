{{ define "MachinePoolResourceBase" }}
{{- $envAll := index . 0 -}}
{{- $machinepool_def := index . 1 -}}

apiVersion: {{ include "getApiVersion" "MachinePool" }}
kind: MachinePool
metadata:
  name: {{ $machinepool_def.machinepool_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
{{ $machinepool_def.labels | toYaml | indent 4 }}
  annotations: {{ $machinepool_def | dig "metadata" "annotations" dict | toYaml | nindent 4 }}
spec:
  clusterName: {{ $envAll.Values.name }}
  replicas: {{ $machinepool_def.replicas }}
  template:
    metadata:
      labels:
        cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
    spec:
      version: >-
        {{ $envAll.Values.k8s_version }}
      clusterName: {{ $envAll.Values.name }}
      {{- if hasKey $machinepool_def "config_resource_kind" }}
      bootstrap:
        configRef:
          apiVersion: {{ include "getApiVersion" $machinepool_def.config_resource_kind }}
          kind: {{ $machinepool_def.config_resource_kind }}
          name: {{ $machinepool_def.config_resource_name }}
          namespace: {{ $envAll.Release.Namespace }}
      {{- end }}
      infrastructureRef:
        apiVersion: {{ include "getApiVersion" $machinepool_def.machinepool_resource_kind }}
        kind: {{ $machinepool_def.machinepool_resource_kind }}
        name: {{ $machinepool_def.machinepool_resource_name }}
        namespace: {{ $envAll.Release.Namespace }}

{{- end }}


{{- define "ConfigResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinepool_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $machinepool_def.config_resource_kind }}
kind: {{ $machinepool_def.config_resource_kind }}
metadata:
  name: {{ $machinepool_def.machinepool_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
{{ $machinepool_def.labels | toYaml | indent 4 }}
  annotations:
    "helm.sh/resource-policy": keep
{{- end -}}


{{- define "XMachinePoolResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinepool_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $machinepool_def.machinepool_resource_kind }}
kind: {{ $machinepool_def.machinepool_resource_kind }}
metadata:
  name: {{ $machinepool_def.machinepool_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
{{ $machinepool_def.labels | toYaml | indent 4 }}
  annotations:
    "helm.sh/resource-policy": keep


{{- end -}}
