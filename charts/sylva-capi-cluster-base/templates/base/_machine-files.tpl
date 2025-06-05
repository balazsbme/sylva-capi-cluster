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

{{- define "prepull" -}}
- path: "/opt/sylva/bin/prepull.sh"
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/bash
    echo "----START PREPULL----"
    shopt -s expand_aliases
    source ~/.bashrc
    NODES_COUNT=$(kubectl get nodes -l node-role.kubernetes.io/control-plane --no-headers | wc -l)
    echo $NODES_COUNT
    if [[ $NODES_COUNT -eq 1 ]]; then
      READ_FROM_START=true
    elif [[ $NODES_COUNT -eq 2 ]]; then
      READ_FROM_START=false
    else
      echo "do nothing"
      exit 0
    fi
    while ! kubectl get configmap images -n default &>/dev/null; do
      echo "wait..."
      sleep 10s
    done
    units_json=$(kubectl get configmap -n default images -o jsonpath='{.data.units}')
    images_json=$(kubectl get configmap -n default images -o jsonpath='{.data.images}')

    echo "$units_json" | jq -r 'to_entries[] | select(.value == true) | .key' | while IFS= read -r unit; do
      echo "Unit: $unit"

      images=$(echo "$images_json" | jq -r --arg key "$unit" '.[$key] // empty')

        if [ -n "$images" ]; then
            echo "$images" | jq -r '.[]' | while IFS= read -r image; do
                echo "Pull image: $image"
                crictl pull "$image"
            done
        else
            echo "No image defined for unit : $unit"
        fi
    done
{{- end }}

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

{{- define "control_plane_resource_requests" -}}
{{- if .control_plane.rke2.control_plane_resource_requests }}
- path: /etc/rancher/rke2/config.yaml.d/config.yaml
  owner: root:root
  permissions: "0640"
  content: |
    control-plane-resource-requests:
{{ include "transform_dict_to_list" .control_plane.rke2.control_plane_resource_requests | indent 6 }}
{{- end }}
{{- end }}
