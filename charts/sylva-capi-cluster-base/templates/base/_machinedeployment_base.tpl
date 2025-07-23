{{ define "MachineDeploymentResourceBase" }}
{{- $envAll := index . 0 -}}
{{- $machinedeployment_def := index . 1 -}}

apiVersion: {{ include "getApiVersion" "MachineDeployment" }}
kind: MachineDeployment
metadata:
  name: {{ $envAll.Values.name }}-{{ $machinedeployment_def.machinedeployment_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
    {{- $machinedeployment_def.labels | toYaml | nindent 4 }}
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    {{- with $machinedeployment_def.annotations }}
      {{- $machinedeployment_def.annotations | toYaml | nindent 4 }}
    {{- end }}
spec:
  clusterName: {{ $envAll.Values.name }}
  replicas: {{ $machinedeployment_def.replicas }}
  selector:
    matchLabels:
      cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
  template:
    metadata:
      labels:
        cluster.x-k8s.io/cluster-name: {{ $envAll.Values.name }}
      annotations:
        "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    spec:
      nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
      version: >-
        {{ $envAll.Values.k8s_version }}
      clusterName: {{ $envAll.Values.name }}
      bootstrap:
        configRef:
          apiVersion: {{ include "getApiVersion" $machinedeployment_def.configtemplate_resource_kind }}
          kind: {{ $machinedeployment_def.configtemplate_resource_kind }}
          name: {{ $machinedeployment_def.configtemplate_resource_name }}
      infrastructureRef:
        apiVersion: {{ include "getApiVersion" $machinedeployment_def.machinetemplate_resource_kind }}
        kind: {{ $machinedeployment_def.machinetemplate_resource_kind }}
        name: {{ $machinedeployment_def.machinetemplate_resource_name }}

{{- end }}


{{- define "ConfigTemplateResourceBase" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $machinedeployment_def.configtemplate_resource_kind }}
kind: {{ $machinedeployment_def.configtemplate_resource_kind }}
metadata:
  name: "" {{/* will be computed later when spec will be finalized */}}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
{{ $machinedeployment_def.labels | toYaml | indent 4 }}
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    "helm.sh/resource-policy": keep
{{- end -}}


{{- define "MachineTemplateResourceBase-MD" -}}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

---
apiVersion: {{ include "getApiVersion" $machinedeployment_def.machinetemplate_resource_kind }}
kind: {{ $machinedeployment_def.machinetemplate_resource_kind }}
metadata:
  name: "" # set later using sha1 from spec.template.spec
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    role: worker
{{ $machinedeployment_def.labels | toYaml | indent 4 }}
  annotations:
    "release.helm.sh/revision": "{{ $envAll.Release.Revision }}"
    "helm.sh/resource-policy": keep
spec:
  template:
    spec: {}

{{- end -}}
