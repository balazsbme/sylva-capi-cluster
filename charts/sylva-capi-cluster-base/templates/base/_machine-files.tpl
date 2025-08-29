{{/*
Create the machine files defined from external files through chart values .additional_files
*/}}
{{- define "additional_files" -}}
{{- $envAll := index . 0 -}}
{{- $additional_files := index . 1 -}}
{{- range $file, $file_specs := $additional_files }}
- owner: {{ $file_specs.owner }}
  permissions: {{ $file_specs.permissions | quote }}
  {{- if $file_specs.path }}
  path: {{ $file_specs.path }}
  {{- else }}
  path: {{ $file }}
  {{- end }}
  {{- if $file_specs.content }}
    {{- if $file_specs.encoding }}
  encoding: {{ $file_specs.encoding }}
  content: |
{{ $file_specs.content | indent 4 }}
    {{- else }}
      {{/*********** protect $file_specs.content from unwanted evaluation
      Helm supports only Base64 & Base32 encoding, https://helm.sh/docs/chart_template_guide/function_list/#encoding-functions
      out of which CABPK & CABPR only support base64 */}}
  encoding: base64
  content: |
{{ $file_specs.content | b64enc | indent 4 }}
    {{- end }}
  {{- else if $file_specs.content_file }}
    {{- if not ($envAll.Files.Glob ($file_specs.content_file | clean)) }}
      {{- fail (printf "no such file exists: %s" $file_specs.content_file) -}}
    {{- end }}
    {{- if $file_specs.encoding }}
  encoding: {{ $file_specs.encoding }}
  content: |
{{ $envAll.Files.Get $file_specs.content_file | indent 4 }}
    {{- else }}
      {{/*********** protect $file_specs.content_file contents from unwanted evaluation
      Helm supports only Base64 & Base32 encoding, https://helm.sh/docs/chart_template_guide/function_list/#encoding-functions
      out of which CABPK & CABPR only support base64 */}}
  encoding: base64
  content: |
{{ $envAll.Files.Get $file_specs.content_file | b64enc | indent 4 }}
    {{- end }}
  {{- else if $file_specs.content_k8s_secret }}
  contentFrom:
    secret: {{ $file_specs.content_k8s_secret | toJson }}
  {{- end }}
{{- end }}
{{ end }}

{{- define "additional_ca" -}}
  {{- $values := . -}}
  {{- $additional_ca := $values.additional_ca -}}
  {{- $additional_ca_delayed_update := $values.additional_ca_delayed_update -}}
  {{- if $additional_ca }}
- path: "/var/lib/misc-sylva/sylva-ca.crt"
  owner: root:root
  permissions: "0640"
  content: |
    {{-  $additional_ca | trim | nindent 4 }}
  {{ end }}
  {{- if $additional_ca_delayed_update }}
- path: "/var/lib/misc-sylva/sylva-mgmtca.crt"
  owner: root:root
  permissions: "0755"
  contentFrom:
    secret:
      name: secret-node-files
      key: sylva-mgmtca.crt
  {{ end }}
  {{- if or $additional_ca $additional_ca_delayed_update }}
- path: "/opt/sylva/bin/sylva-update-ca.sh"
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/bash
    set -e
    distro=$(lsb_release -i -s)
    ca_path=$([ $distro = "Ubuntu" ] && echo "/usr/local/share/ca-certificates" || echo "/etc/pki/trust/anchors")
    if openssl x509 -in /var/lib/misc-sylva/sylva-mgmtca.crt -text -noout >/dev/null 2>&1;
    then
           cp /var/lib/misc-sylva/sylva-mgmtca.crt $ca_path/sylva-mgmtca.crt
    fi
    if openssl x509 -in /var/lib/misc-sylva/sylva-ca.crt -text -noout >/dev/null 2>&1;
    then
           cp /var/lib/misc-sylva/sylva-ca.crt $ca_path/sylva-ca.crt
    fi
    update-ca-certificates
  {{- else }}{{/* generate a dummy "noop" script for the case where .Values.additional_ca and .Values.additional_ca_delayed_update was not defined */}}
- path: "/opt/sylva/bin/sylva-update-ca.sh"
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/true
  {{ end }}
{{- end }}

