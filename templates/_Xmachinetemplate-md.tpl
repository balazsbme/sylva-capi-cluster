{{- define "XMachineTemplate-MD" }}
---
{{ if eq .Values.capi_providers.infra_provider "capd" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1beta1
kind: DockerMachineTemplate
metadata:
  name: {{ .Values.name }}-md-{{ include "DockerMachineTemplateSpec" . | sha1sum }}
  namespace: default
spec:
  template:
    spec:
{{ include "DockerMachineTemplateSpec" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
kind: OpenStackMachineTemplate
metadata:
  name: {{ .Values.name }}-md-{{ include "OpenStackMachineTemplateSpec-MD" . | sha1sum }}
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
  name: {{ .Values.name }}-md-{{ include "VSphereMachineTemplateSpec-MD" . | sha1sum }}
  namespace: default
  labels:
    role: worker
spec:
  template:
    spec:
{{ include "VSphereMachineTemplateSpec-MD" . | indent 6 }}
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1beta1
kind: Metal3MachineTemplate
metadata:
  name: {{ .Values.name }}-md-{{ include "Metal3MachineTemplateSpec-MD" . | sha1sum }}
  namespace: default
  labels:
    role: worker
spec:
  template:
    spec:
{{ include "Metal3MachineTemplateSpec-MD" . | indent 6 }}
---
{{ include "Metal3DataTemplate-MD" . }}
{{ end }}
{{- end }}
