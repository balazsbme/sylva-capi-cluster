{{- define "capone-secret" -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ .Values.name }} # OpenNebula XML-RPC API credentials passed to ONECluster.spec.secretName
  namespace: {{ .Release.Namespace }}
stringData:
  ONE_XMLRPC: {{ .Values.capone.ONE_XMLRPC }}
  ONE_AUTH: {{ .Values.capone.ONE_AUTH }}
{{- end -}}
