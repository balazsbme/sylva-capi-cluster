{{- define "rke2-backup-s3-credential-secret" -}}
{{- $secret_name := index . 0 -}}
{{- $s3_backup_config := index . 1 -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ $secret_name }}
  labels:
data:
{{ if hasKey $s3_backup_config "cert" }}
  ca.pem: {{ $s3_backup_config.cert | b64enc }}
{{ end }}
  aws_access_key_id: {{ $s3_backup_config.access_key | b64enc }}
  aws_secret_access_key: {{ $s3_backup_config.secret_key | b64enc }}
{{- end -}}


{{- define "rke2-backup-config" -}}
{{- $backup_config := .Values.control_plane.rke2.backupConfig -}}

{{ if $backup_config.schedule -}}
scheduleCron: {{ $backup_config.schedule | quote }}
{{- end }}
{{ if $backup_config.retention -}}
retention: {{ $backup_config.retention | quote }}
{{- end }}
{{ if $backup_config.s3 }}
s3:
  endpoint: {{ $backup_config.s3.endpoint }}
  {{ if hasKey $backup_config.s3 "cert" -}}
  endpointCAsecret:
    namespace: {{ .Release.Namespace }}
    name: {{ printf "%s-rke2-backup-s3-config" .Values.name }}
  {{- end }}
  s3CredentialSecret:
    namespace: {{ .Release.Namespace }}
    name: {{ printf "%s-rke2-backup-s3-config" .Values.name }}
  bucket: {{ $backup_config.s3.bucket }}
  {{ if $backup_config.s3.region -}}
  region: {{ $backup_config.s3.region }}
  {{- end }}
  {{ if $backup_config.s3.folder -}}
  folder: {{ $backup_config.s3.folder }}
  {{- end }}

{{- end -}}

{{- end -}}

{{- define "rke2-cp-files-secret" -}}
{{ $files := hasKey .Subcharts "sylva-capi-cluster-base" | ternary (.Subcharts | dig "sylva-capi-cluster-base" "Files" dict) .Files }}
---
apiVersion: v1
kind: Secret
metadata:
  name: rke2-cp-files
data:
  metallb-resources: |-
    {{ tpl ($files.Get (printf "files/%s" "metallb-resources.yaml.tpl")) . | b64enc }}
{{- end }}
