{{/*
Get Metal3MachineTemplate.spec and return it after replacing the URL host part with an empty string.
For determining Metal3MachineTemplate.metadata.name we need to compute the hash of Metal3MachineTemplate.spec content
without the Scheme/IP/hostname part in m3mt.spec.template.spec.image.checksum & m3mt.spec.template.spec.image.url,
to avoid useless node rolling upgrade after pivot, see https://gitlab.com/sylva-projects/sylva-core/-/issues/621
*/}}
{{- define "Metal3MachineTemplateSpec-remove-url-hostname" }}
{{- $m3mt_spec := . -}}
{{- $m3mt_image_checksum := $m3mt_spec.template.spec.image.checksum -}}
{{- if (hasPrefix "http" $m3mt_spec.template.spec.image.checksum) -}}
  {{- $m3mt_image_checksum = urlParse $m3mt_spec.template.spec.image.checksum -}}
  {{- $_ := set $m3mt_image_checksum "scheme" "http" -}}
  {{- $_ := set $m3mt_image_checksum "host" "" -}}
  {{- $m3mt_image_checksum = urlJoin $m3mt_image_checksum -}}
{{- end -}}
{{- $m3mt_image_url := urlParse $m3mt_spec.template.spec.image.url -}}
{{- $_ := set $m3mt_image_url "scheme" "http" -}}
{{- $_ := set $m3mt_image_url "host" "" -}}
{{- $m3mt_image_url = urlJoin $m3mt_image_url -}}
{{- $m3mt_spec_replaced := mergeOverwrite (deepCopy $m3mt_spec) (dict "template" (dict "spec" (dict "image" (dict "checksum" $m3mt_image_checksum
                                                                                                                  "url"      $m3mt_image_url))))
-}}
{{- $m3mt_spec_replaced | toYaml -}}
{{- end -}}

{{/*
capm3 image details

Helper to produce the Metal3MachineTemplate.spec.template.spec.image specification

It reads a dict correponding to merging the different levels
of .capm3, .control_plane.capm3, .machine_deployment_defaults.capm3, .machine_deploymets.*.capm3
and computes the image details with following logic:

- an error is raised if the dict contains both "image_key" and "machine_image_url"
- if the passed dict contains "image_key", and .os_images has a key for that <image_key>, we'll use details from .Values.os_images.<image_key>
  - an error is raised if ".Values.os_images" has no key equal to <image_key>,
  - or if its value for that <image_key> misses any of "sha256", "image-format", "filename" keys
- or else, the image spec is generated from the provided dictionary using the keys
  "machine_image_checksum", "machine_image_checksum_type", "machine_image_format", "machine_image_url"
  - an error is raised if the dict misses any of those

- for "image_key" or "os_image_selector" settings, it checks that the selected
  image is served by the os-image-server component (based on .Values.capm3_os_image_server_images)
  and with a matching OS image checksum

It is called, for instance:

{{ include "capm3-image" (tuple $envAll ".capm3/.control_plane.capm3" (mergeOverwrite (deepcopy .Values.capm3) (deepcopy .Values.control_plane.capm3))) }}

                                        ^ only for error messages

which would produce:

    checksum: http://11.11.11.11/opensuse-15-5-hardened-rke2-1-28-8.raw.sha256sum
    checksumType: sha256
    format: raw
    url: http://11.11.11.11/opensuse-15-5-hardened-rke2-1-28-8.raw

*/}}

{{- define "capm3-image" -}}
  {{- $envAll := index . 0 -}}
  {{- $context := index . 1 -}}{{/* this is just used to display useful error messages */}}
  {{- $def := index . 2 -}}

  {{- $image_key := tuple $def $envAll.Values $envAll.Values.os_images $context | include "compute-image-key" -}}

  {{- if and $image_key $def.machine_image_url -}}
    {{- fail (printf "%s: both .image_key/.os_image_selector and .machine_image_url are set or inherited, need to choose one (set the other to '')" $context) -}}
  {{- end -}}
  {{- if $image_key -}}
    {{- $os_image_info := $envAll.Values.os_images | dig $image_key "" | required (printf "%s: nothing in os_images for image_key %s" $context $image_key) }}
    {{- $os_image_checksum := $os_image_info | dig "sha256" "" | required (printf "%s: no sha256 in os_images.%s" $context $image_key) -}}

    {{- if not ($envAll.Values.capm3_os_image_server_images | dig $os_image_checksum "available" false) -}}
      {{- fail (printf "image %s/%s is currently not served by mgmt cluster os-image-server" $os_image_checksum $image_key) -}}
    {{- end -}}

    {{- $base_os_image_server_url := ternary ( printf "http://os-image-server-%s.os-images.svc.cluster.local:8080" $image_key ) ( printf "%s://%s" ($envAll.Values.capm3.image_provisioning_scheme) ($envAll.Values.capm3.image_provisioning_host | default $envAll.Values.mgmt_cluster_ip) ) $envAll.Values.capm3.use_os_image_server_service_urls -}}
checksum: {{ $os_image_checksum }}
checksumType: sha256
format: {{ $os_image_info | dig "image-format" "" | required (printf "%s: no image-format in os_images.%s" $context $image_key) }}
url: {{ $base_os_image_server_url }}/{{ $os_image_info | dig "filename" "" | required (printf "%s: no filename in os_images.%s" $context $image_key) }}
  {{- else if and $def.machine_image_checksum $def.machine_image_checksum_type $def.machine_image_format $def.machine_image_url -}}
checksum: {{ $def.machine_image_checksum }}
checksumType: {{ $def.machine_image_checksum_type }}
format: {{ $def.machine_image_format }}
url: {{ $def.machine_image_url }}
  {{- else -}}
    {{- fail (printf "%s: neither .os_image_selector, .image_key or the set of .machine_image_(checksum,checksum_type,format,url) are set or inherited, you need to define something to specificy the OS image to use." $context) -}}
  {{- end -}}
{{- end -}}

{{- define "capm3-sylva-longhorn-disks" -}}
  {{- $envAll := index . 0 -}}
sylva_longhorn_disks: |
  {{- if eq $envAll.Values.agent_config_format "ignition" -}}
  sylva_longhorn_disks_base64e=$(grep -oP "(?<=\"sylva_longhorn_disks\": \")[a-zA-Z0-9=]*(?=\")" /mnt/openstack/latest/meta_data.json)
  {{- else -}}
  sylva_longhorn_disks_base64e="{{`{{ds.meta_data.sylva_longhorn_disks}}`}}"
  {{- end -}}
  sylva_longhorn_disks=$(echo "$sylva_longhorn_disks_base64e" | base64 -d)
{{- end -}}
