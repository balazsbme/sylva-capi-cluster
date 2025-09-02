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
  {{- $additional_ca := "" }}
  {{- if $values.mgmt_ca -}}
  {{- $additional_ca := $values.mgmt_ca -}}
  {{- end }}
  {{- if $values.additional_ca -}}
  # Trick to correctly format the chain
  {{- $additional_ca := print $additional_ca $values.additional_ca  -}}
  {{- end }}
  {{- if $additional_ca }}  
- path: "/var/lib/misc-sylva/sylva-ca.crt"
  owner: root:root
  permissions: "0640"
  content: |
    {{-  $additional_ca | trim | nindent 4 }}
- path: "/opt/sylva/bin/sylva-update-ca.sh"
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/bash
    set -e
    distro=$(lsb_release -i -s)
    if [[ $distro == "Ubuntu" ]];
    then
           cp /var/lib/misc-sylva/sylva-ca.crt  /usr/local/share/ca-certificates/sylva-ca.crt
    else
           cp /var/lib/misc-sylva/sylva-ca.crt  /etc/pki/trust/anchors/sylva-ca.crt
    fi
    update-ca-certificates
  {{- else }}{{/* generate a dummy "noop" script for the case where .Values.additional_ca was not defined */}}
- path: "/opt/sylva/bin/sylva-update-ca.sh"
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/true
  {{ end }}
{{- end }}

{{- define "set-sssd-config" -}}
  {{- $sssd_config := . -}}
- path: "/etc/sssd/sssd.conf"
  owner: root:root
  permissions: "0640"
  content: |
  {{- if $sssd_config.enabled }}
    [sssd]
    services = nss, pam, sudo
    config_file_version = 2
    domains = {{ $sssd_config.realm }}
    debug_level = {{ $sssd_config.debug_level }}

    [nss]
    fallback_homedir = /home/%u
    default_shell = /bin/bash
    debug_level = {{ $sssd_config.debug_level }}

    [domain/{{ $sssd_config.realm }}]
    id_provider = {{ $sssd_config.provider }}
    debug_level = {{ $sssd_config.debug_level }}
    idp_type = {{ $sssd_config.type }}:{{ $sssd_config.base_url }}/admin/realms/{{ $sssd_config.realm }}/
    idp_client_id = {{ $sssd_config.client_id }}
    idp_client_secret = {{ $sssd_config.client_secret }}
    idp_token_endpoint = {{ $sssd_config.base_url }}/realms/{{ $sssd_config.realm }}/protocol/openid-connect/token
    idp_userinfo_endpoint = {{ $sssd_config.base_url }}/realms/{{ $sssd_config.realm }}/protocol/openid-connect/userinfo
    idp_device_auth_endpoint = {{ $sssd_config.base_url }}/realms/{{ $sssd_config.realm }}/protocol/openid-connect/auth/device
    idp_id_scope = profile
    idp_auth_scope = openid profile email
    auto_private_groups = true
    use_fully_qualified_names = false

  {{- else }}{{/* generate a dummy "noop" script for the case where .Values.additional_ca was not defined */}}
    [sssd]
    services = nss
    config_file_version = 2
  {{ end }}
{{- end }}
