{{- define "create-ca-secret-for-node" -}}
{{- $envAll := index . 0 -}}
{{- $ca_delayed := $envAll.Values.additional_ca_delayed_update -}}
{{- $decodedBase64 := $ca_delayed | default "" | b64dec -}}
{{- $cacert := ternary $ca_delayed $decodedBase64 (contains "illegal" $decodedBase64) -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: secret-node-files
stringData:
  sylva-mgmtca.crt: |
    {{ $cacert | default "" | nindent 4 | trim }}
---
{{- end -}}
