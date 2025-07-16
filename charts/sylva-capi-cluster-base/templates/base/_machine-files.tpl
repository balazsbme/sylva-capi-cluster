{{/*
Create the registry hosts .toml file
*/}}
{{- define "registry_mirrors" -}}
{{- $registryMirrors := get .Values "registry_mirrors" | default dict -}}
{{- $defaultSettings := get $registryMirrors "default_settings" | default dict -}}
{{- range $registry, $mirrors := get $registryMirrors "hosts_config" | default dict }}

  {{- $registryUrl := printf "https://%s" $registry }}
  {{- $defaultMirror := $registryUrl }}

  {{- range $_, $config := $mirrors }}
    {{- if get $config "is_default_mirror" }}
        {{- if (ne $defaultMirror $registryUrl) }}
          {{- fail (printf "Error: More than one default mirror found for registry '%s'" $registry) }}
        {{- end }}
        {{- $defaultMirror = $config.mirror_url }}
    {{- end }}
  {{- end }}

- path: /etc/containerd/registry.d/{{ $registry }}/hosts.toml
  owner: root
  permissions: "0644"
  content: |
    server = "{{ $defaultMirror }}"
    {{- range $_, $config := $mirrors }}
    [host."{{ $config.mirror_url }}"]
    {{- range $setting,$value := mergeOverwrite (deepCopy $defaultSettings) (get $config "registry_settings" | default dict) }}
      {{ $setting }} = {{ $value | toJson }}
{{- end }}
{{- end }}
{{- end }}
{{ end }}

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

{{- define "kube_apiserver_requests" -}}
{{- $values := . -}}
{{- $cpu := $values.control_plane.rke2.kube_apiserver_requests.cpu -}}
{{- $memory := $values.control_plane.rke2.kube_apiserver_requests.memory -}}
- path: "/etc/rancher/rke2/config.yaml.d/config.yaml"
  owner: root:root
  permissions: "0640"
  content: |
    control-plane-resource-requests:
      - kube-apiserver-cpu={{ $cpu }}
      - kube-apiserver-memory={{ $memory }}
{{- end }}
