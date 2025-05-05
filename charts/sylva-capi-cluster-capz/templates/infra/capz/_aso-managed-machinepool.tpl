{{- define "AzureASOManagedMachinePool-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinepool_def := index . 1 -}}

spec:
  resources:
  - apiVersion: {{ include "getApiVersion" "ASOManagedClustersAgentPool" }}
    kind: ManagedClustersAgentPool
    metadata:
      annotations:
        serviceoperator.azure.com/credential-from: {{ $envAll.Values.name }}-aso-credential
      name: {{ $machinepool_def.machinepool_resource_name }}
    spec:
      azureName: {{ $machinepool_def.machinepool_name }}
      owner:
        name: {{ $envAll.Values.name }}
      {{ $machinepool_def.capz | toYaml | nindent 6 }}
{{- end }}
