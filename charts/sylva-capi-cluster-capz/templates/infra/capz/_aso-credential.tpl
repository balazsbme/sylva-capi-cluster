{{- define "AzureASOCredential" }}
  {{- $envAll := index . 0 -}}
  {{- $credentials := index . 1 -}}

---
apiVersion: v1
kind: Secret
metadata:
  name: {{ $envAll.Values.name }}-aso-credential
  namespace: {{ $envAll.Release.Namespace }}
type: Opaque
data:
  AZURE_CLIENT_ID: {{ $credentials.clientId | b64enc }}
  AZURE_CLIENT_SECRET: {{ $credentials.clientSecret | b64enc }}
  AZURE_SUBSCRIPTION_ID: {{ $credentials.subscriptionId | b64enc }}
  AZURE_TENANT_ID: {{ $credentials.tenantId | b64enc }}


{{- end }}
