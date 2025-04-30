{{- define "XMachineTemplate-CP" }}
{{- $envAll := . }}
---
{{ if eq .Values.capi_providers.infra_provider "capd" }}
apiVersion: {{ include "getApiVersion" "DockerMachineTemplate" }}
kind: DockerMachineTemplate
metadata:
  name: {{ .Values.name }}-cp-{{ include "DockerMachineTemplateSpec" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ include "DockerMachineTemplateSpec" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
apiVersion: {{ include "getApiVersion" "OpenStackMachineTemplate" }}
kind: OpenStackMachineTemplate
metadata:
  name: {{ .Values.name }}-cp-{{ include "OpenStackMachineTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  labels:
    role: control-plane
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ include "OpenStackMachineTemplateSpec-CP" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
apiVersion: {{ include "getApiVersion" "VSphereMachineTemplate" }}
kind: VSphereMachineTemplate
metadata:
  name: {{ .Values.name }}-cp-{{ include "VSphereMachineTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ include "VSphereMachineTemplateSpec-CP" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capone" }}
apiVersion: {{ include "getApiVersion" "ONEMachineTemplate" }}
kind: ONEMachineTemplate
metadata:
  name: {{ .Values.name }}-cp-{{ include "ONEMachineTemplateSpec-CP" . | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ include "ONEMachineTemplateSpec-CP" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
apiVersion: {{ include "getApiVersion" "Metal3MachineTemplate" }}
kind: Metal3MachineTemplate
metadata:
  name: {{ .Values.name }}-cp-{{ include "Metal3MachineTemplateSpec-CP" . | include "Metal3MachineTemplateSpec-remove-url-hostname" | sha1sum | trunc 10 }}
  namespace: {{ .Release.Namespace }}
  labels:
    role: control-plane
  annotations:
    "helm.sh/resource-policy": keep
spec:
{{ include "Metal3MachineTemplateSpec-CP" . | indent 2 }}
---
{{ include "Metal3DataTemplate-CP" . }}
{{- if ne .Values.agent_config_format "ignition" }}
{{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}

# NOTE: API explained at https://github.com/metal3-io/ip-address-manager/blob/main/docs/api.md#ippool
{{- $networks := mergeOverwrite (deepCopy .Values.capm3.networks) (deepCopy (.Values.control_plane.capm3.networks | default dict)) }}
{{- tuple $envAll $networks | include "validate-networks" }}
{{- range $network_name, $network_def := $networks }}
---
apiVersion: {{ include "getApiVersion" "IPPool" }}
kind: IPPool
metadata:
  name: {{ printf "%s-%s-pool" $envAll.Values.name $network_name }}
  namespace: {{ $envAll.Release.Namespace }}
spec:
  clusterName: {{ $envAll.Values.name }}
{{/* namePPrefix was partially hardcoded until now, so we need to keep the same values for backward compatibility and upgrades since this field is immutable */}}
  {{- $prefix := "" }}
  {{- if eq $network_name "primary" }}
    {{- $prefix = "bmv4" }}
  {{- else if eq $network_name "provisioning" }}
    {{- $prefix = "prov" }}
  {{- else }}
    {{- $prefix = $network_name }}
  {{- end }}
  namePrefix: {{ $envAll.Values.name }}-{{ $prefix }}
  {{- if $network_def.gateway }}
  gateway: {{ $network_def.gateway }}
  {{- end }}
  pools:
  - start: {{ $network_def.start }}
    end: {{ $network_def.end }}
  prefix: {{ regexSplit "/" $network_def.subnet -1 | last }}
  {{- $startIP := split "." $network_def.start }}
  {{- $endIP := split "." $network_def.end }}
  {{- $preAllocationsExist := false }}
  {{- range $bmh_name, $_ := $envAll.Values.baremetal_hosts }}
    {{- with index $envAll.Values.baremetal_hosts $bmh_name "ip_preallocations" }}
      {{- if hasKey . $network_name }}
        {{- $ip := index . $network_name }}
        {{- $checkIP := split "." $ip }}
        {{- if and (eq $startIP._0 $checkIP._0) (eq $startIP._1 $checkIP._1) (eq $startIP._2 $checkIP._2) (and (ge (int $checkIP._3) (int $startIP._3)) (le (int $checkIP._3) (int $endIP._3))) }}
          {{- if not $preAllocationsExist }}
  preAllocations:
            {{- $preAllocationsExist = true }}
          {{- end }}
    {{ printf "%s-%s-%s-%s-pool" $envAll.Values.name $bmh_name $envAll.Values.name $network_name }}: {{ $ip }}
        {{ else }}
          {{ printf "[ERROR] Pre-allocated IP %s is not inside the '%s' network allocation range %s-%s " $ip $network_name $network_def.start $network_def.end | fail }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end }} {{- /* if ne .Values.agent_config_format "ignition" */ -}}
{{- end }}
{{- end }}
