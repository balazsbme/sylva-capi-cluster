{{- define "cabpoa-controlplane-bootstrap-provider" -}}
control-plane-def: cabpoa-control-plane-def-overwrite
control-plane-kind: AgentControlPlane
control-plane-spec: AgentControlPlaneSpec
bootstrap-cluster-spec-def: cabpoa-cluster-spec-def
{{- end -}}

{{- define "cabpoa-machinedeployment-bootstrap-provider" -}}
config-template-kind: AgentBootstrapConfigTemplate
config-template-spec: OpenShiftAgentBootstrapConfigTemplateSpec
{{- end -}}


{{- define "cabpoa-control-plane-def-overwrite" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $labels := index . 2 -}}

  {{- $additional_resources := list -}}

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
    {{ $additional_resources := append $additional_resources (include "cabpoa-registry-mirrors" $envAll) }}
  {{- end -}}
  {{ $additional_resources := append $additional_resources (include "cabpoa-pull-secret" (tuple $envAll $openshiftPullSecret)) }}


  {{- if ne .Values.agent_config_format "ignition" }}
    {{/* The followings are for "cloud-config" systems, skip for "ignition" systems */}}
    {{- if .Values.capm3.provisioning_pool_name }}
      {{ $additional_resources := append $additional_resources (include "provisioning-ippool" $envAll) }}
    {{- end -}}
    {{ $additional_resources := append $additional_resources (include "primary-ippool" $envAll) }}
  {{- end -}}



  {{- dict "control-plane-def" $control_plane_def
         "additional-resources" $additional_resources
    | toJson -}}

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

{{- define "cabpoa-cluster-spec-def" -}}
  {{- $envAll := index . 0 -}}
  {{- $cluster_spec := index . 1 -}}

  {{- unset $cluster_spec.clusterNetwork "serviceDomain" -}}

  {{- $cluster_spec | toJson -}}
{{- end -}}
