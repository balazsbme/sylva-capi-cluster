{{- define "controlplane-providers" -}}

{{- include (printf "%s-controlplane-infra-provider" .infra_provider) . }}
{{ include (printf "%s-controlplane-bootstrap-provider" .bootstrap_provider) . -}}

{{- end -}}

{{- define "scc-base.controlplane" -}}
  {{- $provider_config := include "controlplane-providers" .Values.capi_providers | fromYaml -}}

  {{- $control_plane_resource_kind := index $provider_config "control-plane-kind" -}}
  {{- $control_plane_resource_name := printf "%s-control-plane" .Values.name -}}

  {{- if (tuple . "cluster-resource" | include "in-resource-groups") -}}

    {{- $cluster_resource_kind := index $provider_config "cluster-kind" -}}
    {{- $cluster_resource_name := .Values.name -}}

    {{- $cluster_resource_spec := tuple . $control_plane_resource_kind $control_plane_resource_name $cluster_resource_kind $cluster_resource_name | include "ClusterSpec" | indent 0 | fromYaml -}}
    {{- $overwrite_template := $provider_config | dig "bootstrap-cluster-spec-def" nil -}}
    {{- if $overwrite_template -}}
      {{- $cluster_resource_spec := tuple . $cluster_resource_spec | include $overwrite_template . | fromJson -}}
    {{- end -}}

---
apiVersion: {{ include "getApiVersion" "Cluster" }}
kind: Cluster
metadata:
    {{- if .Values.prevent_deletion }}
  annotations:
    "helm.sh/resource-policy": keep
    {{- end }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ .Values.name }}
  name: {{ .Values.name }}
  namespace: {{ .Release.Namespace }}
spec: {{ $cluster_resource_spec | toYaml | nindent 2 }}
  {{- end -}}

  {{- if tuple . "base" | include "in-resource-groups" }}

    {{- $x_cluster_resource_kind := index $provider_config "cluster-kind" -}}
    {{- $x_cluster_resource_name := .Values.name }}

    {{- $x_cluster_resource := include "XCluster" (tuple . $x_cluster_resource_kind $x_cluster_resource_name) | fromYaml -}}
    {{- $overwrite_template := $provider_config | dig "cluster-spec" nil -}}
    {{- if $overwrite_template -}}
      {{- $x_cluster_resource := tuple . $x_cluster_resource | include $overwrite_template | fromJson -}}
    {{- end }}

---
{{ $x_cluster_resource | toYaml }}


    {{- $control_plane_def := dict -}}
    {{- $control_plane_def := mergeOverwrite $control_plane_def .Values.control_plane -}}
    {{- $_ := set $control_plane_def "control_plane_replicas" .Values.control_plane_replicas -}}

    {{- /*********** Prepare complete labels used in generated object */ -}}
    {{- $labels := dict -}}
    {{- $_ := mergeOverwrite $labels (deepCopy ($control_plane_def | dig "metadata" "labels" dict)) -}}
    {{- $_ := mergeOverwrite $labels (include "sylva-capi-cluster.labels" . | fromYaml) -}}

    {{- /*********** Merge append the control_plane.additional_commands with additional_commands */ -}}
    {{- $control_plane_additional_commands := deepCopy (.Values.additional_commands | default dict) -}}
    {{- if .Values.control_plane.additional_commands }}
      {{- tuple $control_plane_additional_commands .Values.control_plane.additional_commands | include "merge-append" }}
    {{- end }}
    {{- $_ := set $control_plane_def "additional_commands" $control_plane_additional_commands -}}

    {{- /*********** Overwrite control_plane_def regarding the bootstrap using templates provided as parameter */ -}}
    {{- $overwrite_template := $provider_config | dig "control-plane-def" nil -}}
    {{- if $overwrite_template -}}
      {{- $overwrite := tuple . $control_plane_def $labels | include $overwrite_template | fromJson -}}
      {{- $control_plane_def := index $overwrite "control-plane-def" -}}
      {{- range $additional_resource := index $overwrite "additional-resources" -}}
        {{- $additional_resource | toYaml -}}
      {{- end -}}
    {{- end -}}

    {{- /*********** Overwrite control_plane_def regarding the infrastructure using templates provided as parameter */ -}}
    {{- $overwrite_template := $provider_config | dig "control-plane-def" nil -}}
    {{- if $overwrite_template -}}
      {{- $overwrite := tuple . $control_plane_def $labels | include $overwrite_template | fromJson -}}
      {{- $control_plane_def := index $overwrite "control-plane-def" -}}
      {{- range $additional_resource := index $overwrite "additional-resources" -}}
        {{- $additional_resource | toYaml -}}
      {{- end -}}
    {{- end -}}

    {{- $machine_template_resource_kind := index $provider_config "machine-template-kind" -}}
    {{- $machine_template_resource_template_spec := tuple . $control_plane_def | include (index $provider_config "machine-template-spec") -}}
    {{- $machine_template_resource_template_spec_for_name := $machine_template_resource_template_spec -}}
    {{- $machine_template_resource_name_overwrite := $provider_config | dig "machine-template-name-overwrite" nil -}}
    {{- if $machine_template_resource_name_overwrite -}}
      {{- $machine_template_resource_template_spec_for_name := $machine_template_resource_template_spec_for_name | include $machine_template_resource_name_overwrite -}}
    {{- end -}}
    {{- $machine_template_resource_name := printf "%s-cp-%s" .Values.name ($machine_template_resource_template_spec_for_name | sha1sum | trunc 10) -}}

    {{- $control_plane_resource_spec := tuple . $control_plane_def $machine_template_resource_kind $machine_template_resource_name | include (index $provider_config "control-plane-spec") -}}

---
apiVersion: {{ include "getApiVersion" $machine_template_resource_kind }}
kind: {{ $machine_template_resource_kind }}
metadata:
  name: {{ $machine_template_resource_name }}
  namespace: {{ .Release.Namespace }}
  labels:
    role: control-plane
{{ $labels | toYaml | indent 4 }}
  annotations:
    "helm.sh/resource-policy": keep
spec:
  template:
    spec:
{{ $machine_template_resource_template_spec | indent 6 }}

---
apiVersion: {{ include "getApiVersion" $control_plane_resource_kind }}
kind: {{ $control_plane_resource_kind }}
metadata:
  name: {{ $control_plane_resource_name }}
  namespace: {{ .Release.Namespace }}
  labels:
{{ $labels | toYaml | indent 4 }}
{{- if .Values.prevent_deletion }}
  annotations:
    "helm.sh/resource-policy": keep
{{- end }}
spec: {{- $control_plane_resource_spec | indent 2 -}}

  {{- end -}}

{{- end -}}
