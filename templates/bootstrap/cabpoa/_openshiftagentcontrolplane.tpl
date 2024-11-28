{{- define "AgentControlPlaneSpec" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $machine_template_resource_kind := index . 2 -}}
  {{- $machine_template_resource_name := index . 3 -}}

{{/* For OKD, a default dummy pull secret can be used; for OpenShift, user can acquire a pull secret
     from https://console.redhat.com/openshift/install/pull-secret.
     If a pull secret is provided, it will overwrite the default dummy one */}}
{{- $openshiftPullSecret := "eyJhdXRocyI6eyJmYWtlIjp7ImF1dGgiOiJhV1E2Y0dGemN3bz0ifX19" }}
{{- if (dig "pullSecret" "" .Values.openshift) }}
{{- $openshiftPullSecret = .Values.openshift.pullSecret | b64enc }}
{{- end }}

{{- $useProxy := and .Values.proxies (not (empty .Values.proxies.http_proxy)) }}
{{- $hasRegistryMirrors := and .Values.registry_mirrors (not (empty .Values.registry_mirrors.hosts_config)) }}
{{- if $hasRegistryMirrors }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Values.name }}-mirror-registry-config
  namespace: {{ .Release.Namespace }}
data:
  registries.conf: |
    unqualified-search-registries = ["registry.access.redhat.com", "docker.io"]
    {{- range $host, $mirrors := .Values.registry_mirrors.hosts_config }}
    [[registry]]
    prefix = "{{ $host }}"
    location = "{{ $host }}"
      {{- range $mirror := $mirrors }}
      [[registry.mirror]]
      location = "{{ $mirror.mirror_url | replace "http://" "" | replace "https://" "" }}"
      {{- if hasPrefix "http://" $mirror.mirror_url }}
      insecure = true
      {{- end }}
      pull-from-mirror = "tag-only"
      {{- end }}
    {{- end }}
{{- end }}
---
apiVersion: v1
kind: Secret
type: kubernetes.io/dockerconfigjson
metadata:
  name: {{ .Values.name }}-pull-secret
  namespace: {{ .Release.Namespace }}
data:
  .dockerconfigjson: {{ $openshiftPullSecret }}
---
apiVersion: {{ include "getApiVersion" "AgentControlPlane" }}
kind: AgentControlPlane
metadata:
  {{- if .Values.prevent_deletion }}
  annotations:
    "helm.sh/resource-policy": keep
  {{- end }}
  name: {{ .Values.name }}-control-plane
  namespace: {{ .Release.Namespace }}
spec:
  replicas: {{ .Values.control_plane_replicas }}
  version: {{ .Values.openshift.version }}
  machineTemplate:
    infrastructureRef:
      namespace: {{ .Release.Namespace }}
      apiVersion: {{ include "getApiVersion" "Metal3MachineTemplate" }}
      kind: Metal3MachineTemplate
      name: {{ .Values.name }}-cp-{{ include "Metal3MachineTemplateSpec-CP" . | include "Metal3MachineTemplateSpec-remove-url-hostname" | sha1sum | trunc 10 }}
  agentBootstrapConfigSpec:
    {{- /* agentBootstrapConfigSpec have an additionalNTPSources, so set the second arg to true */}}
    {{ tuple . true | include "openshiftCommonBootstrapSpec" | nindent 4 }}
    nmStateConfigLabelSelector:
      matchLabels:
        sylva.org/nmstate: {{ .Values.name }}-control-plane
  agentConfigSpec:
    {{- /* agentConfigSpec does not need additionalNTPSources */}}
    {{ tuple . false | include "openshiftCommonBootstrapSpec" | nindent 4 }}
    {{- if $hasRegistryMirrors }}
    imageRegistryRef:
      name: {{ .Values.name }}-mirror-registry-config
    {{- end }}
    releaseImage: {{ .Values.openshift.releaseImage }}
    {{- if dig "baseDomain" "" .Values.openshift | eq "" }}
      {{- fail (printf "openshift cluster requires openshift.baseDomain") }}
    {{- end }}
    baseDomain: {{ .Values.openshift.baseDomain }}
    {{- /* only multiple node will have a VIP, single node does not have VIP */}}
    {{- if gt (len .Values.baremetal_hosts) 1 }}
    # OpenShift need two VIPs, for kube api only on control nodes; one for workload services, on ALL nodes
    # cluster_virtual_ip is used for apiVIP; openshift.ingressVIP is used for ingressVIP
    apiVIPs:
      - {{ .Values.cluster_virtual_ip }}
    {{- if dig "ingressVIP" "" .Values.openshift | eq "" }}
      {{- fail (printf "openshift multi-node cluster requires openshift.ingressVIP") }}
    {{- end }}
    ingressVIPs:
      - {{ .Values.openshift.ingressVIP }}
    {{- end }}
{{- end }}
