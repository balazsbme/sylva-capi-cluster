{{ define "ClusterResourceBase" }}
{{- $envAll := index . 0 -}}
{{- $controlplane_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" "Cluster" }}
kind: Cluster
metadata:
  annotations:
    "release.helm.sh/revision": {{ $envAll.Release.Revision }}
  {{- if $envAll.Values.prevent_deletion }}
    "foo": "bar"
    "helm.sh/resource-policy": keep
  {{- end }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ $controlplane_def.cluster_resource_name }}
  name: {{ $controlplane_def.cluster_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
spec:
  clusterNetwork:
    services:
      cidrBlocks: {{ $envAll.Values.cluster_services_cidrs | toYaml | nindent 8 }}
    pods:
      cidrBlocks: {{ $envAll.Values.cluster_pods_cidrs | toYaml | nindent 8 }}
    serviceDomain: cluster.local
  controlPlaneRef:
    apiVersion: {{ include "getApiVersion" $controlplane_def.controlplane_resource_kind }}
    kind: {{ $controlplane_def.controlplane_resource_kind }}
    name: {{ $controlplane_def.controlplane_resource_name }}
    namespace: {{ $envAll.Release.Namespace }}
  infrastructureRef:
    apiVersion: {{ include "getApiVersion" $controlplane_def.cluster_resource_kind }}
    kind: {{ $controlplane_def.cluster_resource_kind }}
    name: {{ $controlplane_def.cluster_resource_name }}
    namespace: {{ $envAll.Release.Namespace }}

{{- end }}


{{- define "XClusterResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $controlplane_def.cluster_resource_kind }}
kind: {{ $controlplane_def.cluster_resource_kind }}
metadata:
  name: {{ $controlplane_def.cluster_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"

{{- end -}}


{{- define "MachineTemplateResourceBase-CP" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $controlplane_def.machinetemplate_resource_kind }}
kind: {{ $controlplane_def.machinetemplate_resource_kind }}
metadata:
  name: "" # set later using sha1 from spec.template.spec
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    role: control-plane
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    "helm.sh/resource-policy": keep
spec:
  template:
    spec: {}

{{- end -}}


{{- define "ControlPlaneResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $controlplane_def.controlplane_resource_kind }}
kind: {{ $controlplane_def.controlplane_resource_kind }}
metadata:
  name: {{ $controlplane_def.controlplane_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    {{- if $envAll.Values.prevent_deletion }}
    "helm.sh/resource-policy": keep
    {{- end }}
  spec:
    machineTemplate:
      metadata:
        annotations:
          "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
{{- end -}}
