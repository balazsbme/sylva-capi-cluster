{{ define "ClusterResourceBase" }}
{{- $envAll := index . 0 -}}
{{- $controlplane_def := index . 1 -}}

{{- $cp_annotations := deepCopy $envAll.Values.annotations.cluster | default dict }}
{{- if $envAll.Values.prevent_deletion }}
{{- $_ := set $cp_annotations "helm.sh/resource-policy" "keep" }}
{{- end }}
{{- if $envAll.Values.secrets.hash -}}
{{- $_ := set $cp_annotations "sylvaproject.org/cluster-secrets-hash" $envAll.Values.secrets.hash -}}
{{- end -}}

---
apiVersion: {{ include "getApiVersion" "Cluster" }}
kind: Cluster
metadata:
  annotations: {{ $cp_annotations | toYaml | nindent 4 }}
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
    "helm.sh/resource-policy": keep
{{- if $envAll.Values.secrets.hash }}
    "sylvaproject.org/cluster-secrets-hash": {{ $envAll.Values.secrets.hash }}
{{- end }}
spec:
  template:
    spec: {}

{{- end -}}


{{- define "ControlPlaneResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- $cp_annotations := dict -}}
  {{- if $envAll.Values.prevent_deletion -}}
  {{- $_ := set $cp_annotations "helm.sh/resource-policy" "keep" -}}
  {{- end -}}
  {{- if $envAll.Values.secrets.hash -}}
  {{- $_ := set $cp_annotations "sylvaproject.org/cluster-secrets-hash" $envAll.Values.secrets.hash -}}
  {{- end -}}

---
apiVersion: {{ include "getApiVersion" $controlplane_def.controlplane_resource_kind }}
kind: {{ $controlplane_def.controlplane_resource_kind }}
metadata:
  name: {{ $controlplane_def.controlplane_resource_name }}
  namespace: {{ $envAll.Release.Namespace }}
  annotations: {{ $cp_annotations | toYaml | nindent 4 }}
{{- if $envAll.Values.update_MDs_after_CP }}
  # Annotate controlplane machines to ensure that controlplane generation is bumped
  # this won't trigger any rolling update, but allows us to assert when the
  # controlplane controller has finished to handle the current controlplane definition
spec:
  machineTemplate:
    metadata:
      annotations:
        sylva-capi-cluster-helm-revision: "{{ $envAll.Release.Revision }}"
{{- end -}}
{{- end -}}
