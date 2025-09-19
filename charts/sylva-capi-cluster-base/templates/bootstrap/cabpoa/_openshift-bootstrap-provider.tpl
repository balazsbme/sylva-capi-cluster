{{- define "cabpoa-bootstrap-cp-provider" -}}
controlplane-kind: OpenshiftAssistedControlPlane
configtemplate-kind: OpenshiftAssistedConfigTemplate
config-kind: OpenshiftAssistedConfig
controlplane:
  controlplane-resource-overlay: OpenshiftAssistedControlPlane-resource-overlay
  cluster-resource-overlay: cabpoa-cluster-resource-overlay
  additional-resources: cabpoa-controlplane-additional-resources
machinedeployment:
  machinedeployment-resource-overlay: cabpoa-machinedeployment-resource-overlay
  configtemplate-resource-overlay: OpenshiftAssistedConfigTemplate-resource-overlay
machinepool:
  config-resource-overlay: OpenshiftAssistedConfig-resource-overlay
{{- end -}}


{{- define "cabpoa-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

  {{/* For OKD, a default dummy pull secret can be used; for OpenShift, user can acquire a pull secret
     from https://console.redhat.com/openshift/install/pull-secret.
     If a pull secret is provided, it will overwrite the default dummy one */}}
  {{- $openshiftPullSecret := "eyJhdXRocyI6eyJmYWtlIjp7ImF1dGgiOiJhV1E2Y0dGemN3bz0ifX19" }}
  {{- if (dig "pullSecret" "" $envAll.Values.openshift) }}
    {{- $openshiftPullSecret = $envAll.Values.openshift.pullSecret | b64enc }}
  {{- end }}

  {{- $useProxy := and $envAll.Values.proxies (not (empty $envAll.Values.proxies.http_proxy)) }}
  {{- $hasRegistryMirrors := and $envAll.Values.registry_mirrors (not (empty $envAll.Values.registry_mirrors.hosts_config)) }}
  {{- if $hasRegistryMirrors }}
{{ include "cabpoa-registry-mirrors" $envAll }}
  {{- end }}
{{ include "cabpoa-pull-secret" (tuple $envAll $openshiftPullSecret) }}

{{- end -}}


{{- define "cabpoa-registry-mirrors" -}}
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
{{- end -}}

{{- define "cabpoa-pull-secret" -}}
  {{- $envAll := index . 0 -}}
  {{- $openshiftPullSecret := index . 1 -}}

---
apiVersion: v1
kind: Secret
type: kubernetes.io/dockerconfigjson
metadata:
  name: {{ $envAll.Values.name }}-pull-secret
  namespace: {{ $envAll.Release.Namespace }}
data:
  .dockerconfigjson: {{ $openshiftPullSecret }}
{{- end -}}

{{- define "cabpoa-cluster-resource-overlay" -}}
spec:
  clusterNetwork:
    (delete)serviceDomain: null
{{- end -}}


{{- define "cabpoa-machinedeployment-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  template:
    spec:
      (delete)version: null
{{- end -}}
