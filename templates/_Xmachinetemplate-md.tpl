{{- define "XMachineTemplate-MD" }}
---
{{ if eq .Values.capi_providers.infra_provider "capd" }}

{{ else if eq .Values.capi_providers.infra_provider "capo" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
kind: OpenStackMachineTemplate
metadata:
  name: {{ .Values.name }}-worker-{{ include "OpenStackMachineTemplateSpec-MD" | sha1sum }}
  namespace: default
  labels:
    role: worker
spec:
  template:
    spec:
{{ include "OpenStackMachineTemplateSpec-MD" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
kind: VSphereMachineTemplate
metadata:
  name: {{ .Values.name }}-worker-{{ include "VSphereMachineTemplateSpec-MD" | sha1sum }}
  namespace: default
  labels:
    role: worker
spec:
  template:
    spec:
{{ include "VSphereMachineTemplateSpec-MD" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}

{{ end }}
{{- end }}
