{{- define "capv-secret" -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ .Values.name }} # vCenter credentials passed to VSphereCluster.spec.identityRef
  namespace: {{ .Release.Namespace }}
stringData:
  password: {{ .Values.capv.password }}
  username: {{ .Values.capv.username }}
{{- end -}}
