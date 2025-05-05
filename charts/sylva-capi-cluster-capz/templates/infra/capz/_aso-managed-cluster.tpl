{{- define "AzureASOManagedCluster-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  resources:
  - apiVersion: {{ include "getApiVersion" "ASOResourceGroup" }}
    kind: ResourceGroup
    metadata:
      name: {{ $envAll.Values.capz.resourceGroupName }}
      annotations:
        serviceoperator.azure.com/credential-from: {{ $envAll.Values.name }}-aso-credential
        serviceoperator.azure.com/reconcile-policy: skip # do not reconcile or delete, GET only
    spec:
      location: {{ $envAll.Values.capz.location }}

{{- end }}
