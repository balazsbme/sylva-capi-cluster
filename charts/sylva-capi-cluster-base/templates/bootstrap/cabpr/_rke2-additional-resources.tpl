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

{{- define "rke2-files-resources" -}}
{{ $files := hasKey .Subcharts "sylva-capi-cluster-base" | ternary (.Subcharts | dig "sylva-capi-cluster-base" "Files" dict) .Files }}
---
apiVersion: v1
kind: Secret
metadata:
  name: rke2-files
data:
  metallb-resources: |-
    {{ tpl ($files.Get (printf "files/%s" "metallb-resources.yaml.tpl")) . | b64enc }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: rke2-files
data:
  metallb: |
{{ tpl ($files.Get (printf "files/%s" "metallb.yaml.tpl")) . | indent 4 }}
  helm-extra-ca-certs: |
{{ tpl ($files.Get (printf "files/%s" "helm-extra-ca-certs.yaml.tpl")) . | indent 4 }}
  cluster-vip: |
{{ tpl ($files.Get (printf "files/%s" "cluster-vip.yaml.tpl")) . | indent 4 }}
  rke2-calico-crd: |
{{ tpl ($files.Get (printf "files/%s" "rke2-calico-crd.yaml.tpl")) . | indent 4 }}
  rke2-calico: |
{{ tpl ($files.Get (printf "files/%s" "rke2-calico.yaml.tpl")) . | indent 4 }}
  rke2-calico-config: |
{{ tpl ($files.Get (printf "files/%s" "rke2-calico-config.yaml.tpl")) . | indent 4 }}
  rke2-cilium: |
{{ tpl ($files.Get (printf "files/%s" "rke2-cilium.yaml.tpl")) . | indent 4 }}
  rke2-cilium-config: |
{{ tpl ($files.Get (printf "files/%s" "rke2-cilium-config.yaml.tpl")) . | indent 4 }}
  rke2-coredns: |
{{ tpl ($files.Get (printf "files/%s" "rke2-coredns.yaml.tpl")) . | indent 4 }}
  sylva-manifests-install: |
{{ tpl ($files.Get (printf "files/%s" "sylva-manifests-install.sh.tpl")) . | indent 4 }}
  api-vip-service: |
    [Unit]
    Description=Enable access to k8S and rke2 APIs via cluster VIP
    After=network.target

    [Service]
    ExecStart=/opt/sylva/bin/kube-api-vip-dnat.sh

    [Install]
    WantedBy=multi-user.target
  api-vip-dnat: |
    #!/bin/bash

    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 6443 -m tcp -j DNAT --to-destination 127.0.0.1:6443
    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 9345 -m tcp -j DNAT --to-destination 127.0.0.1:9345
  {{ if .Values.audit_policies }}
  audit_policies: |
    apiVersion: audit.k8s.io/v1
    kind: Policy
      {{ if .Values.audit_policies.omitStages }}
    omitStages: {{ .Values.audit_policies.omitStages | toYaml | nindent 4 }}
      {{- end }}
    rules:
    {{ .Values.audit_policies.rules | toYaml | trim | nindent 4 }}
  {{ end }}
{{- end -}}
