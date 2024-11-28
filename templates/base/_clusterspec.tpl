{{ define "ClusterSpec" }}
{{- $envAll := index . 0 -}}
{{- $control_plane_resource_kind := index . 1 -}}
{{- $control_plane_resource_name := index . 2 -}}
{{- $cluster_resource_kind := index . 3 -}}
{{- $cluster_resource_name := index . 4 -}}

clusterNetwork:
  services:
    cidrBlocks: {{ $envAll.Values.cluster_services_cidrs | toYaml | nindent 6 }}
  pods:
    cidrBlocks: {{ $envAll.Values.cluster_pods_cidrs | toYaml | nindent 6 }}
  serviceDomain: cluster.local
controlPlaneRef:
  apiVersion: {{ include "getApiVersion" $control_plane_resource_kind }}
  kind: {{ $control_plane_resource_kind }}
  name: {{ $control_plane_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
infrastructureRef:
  apiVersion: {{ include "getApiVersion" $cluster_resource_kind }}
  kind: {{ $cluster_resource_kind }}
  name: {{ $cluster_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}

{{- end }}


{{- define "XCluster" -}}
  {{- $envAll := index . 0 -}}
  {{- $x_cluster_resource_kind := index . 1 -}}
  {{- $x_cluster_resource_name := index . 2 -}}

apiVersion: {{ include "getApiVersion" $x_cluster_resource_kind }}
kind: {{ $x_cluster_resource_kind }}
metadata:
  name: {{ $x_cluster_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
{{- end -}}
