{{- define "XMachineTemplate-MD" }}
{{- $envAll := . }}
{{- range $machine_deployment_name, $machine_deployment_def := $envAll.Values.machine_deployments }}
---
{{ if eq $envAll.Values.capi_providers.infra_provider "capd" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1beta1
kind: DockerMachineTemplate
metadata:
  name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ include "DockerMachineTemplateSpec" $envAll | sha1sum }}
  namespace: default
  labels:
    role: worker
{{ include "sylva-capi-cluster.labels" $envAll | indent 4 }}
spec:
  template:
    spec:
{{ include "DockerMachineTemplateSpec" $envAll | indent 6 }}
{{ else if eq $envAll.Values.capi_providers.infra_provider "capo" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
kind: OpenStackMachineTemplate
metadata:
  name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ tuple $envAll $machine_deployment_def.network_interfaces | include "OpenStackMachineTemplateSpec-MD" | sha1sum }}
  namespace: default
  labels:
    role: worker
{{ include "sylva-capi-cluster.labels" $envAll | indent 4 }}
spec:
  template:
    spec:
{{ tuple $envAll $machine_deployment_def.network_interfaces | include "OpenStackMachineTemplateSpec-MD" | indent 6 }}
{{ else if eq $envAll.Values.capi_providers.infra_provider "capv" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha5
kind: VSphereMachineTemplate
metadata:
  name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ include "VSphereMachineTemplateSpec-MD" $envAll | sha1sum }}
  namespace: default
  labels:
    role: worker
{{ include "sylva-capi-cluster.labels" $envAll | indent 4 }}
spec:
  template:
    spec:
{{ include "VSphereMachineTemplateSpec-MD" $envAll | indent 6 }}
{{ else if eq $envAll.Values.capi_providers.infra_provider "capm3" }}
apiVersion: infrastructure.cluster.x-k8s.io/v1beta1
kind: Metal3MachineTemplate
metadata:
  name: {{ $envAll.Values.name }}-md-{{ $machine_deployment_name }}-{{ tuple $envAll $machine_deployment_name $machine_deployment_def.network_interfaces | include "Metal3MachineTemplateSpec-MD" | sha1sum }}
  namespace: default
  labels:
    role: worker
{{ include "sylva-capi-cluster.labels" $envAll | indent 4 }}
spec:
  template:
    spec:
{{ tuple $envAll $machine_deployment_name $machine_deployment_def.network_interfaces | include "Metal3MachineTemplateSpec-MD" | indent 6 }}
---
{{ tuple $envAll $machine_deployment_name $machine_deployment_def.network_interfaces | include "Metal3DataTemplate-MD" }}
{{ end }}
{{- end }}
{{- end }}
