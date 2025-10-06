
{{/*
capo-image

Helper to produce the image.filter.name/image.id specification for a CAPO OpenStackMachineTemplate.spec.template.spec

It reads a dict correponding to merging the different levels
of .capo .control_plane.capo .machine_deployment_defaults.capo, .machine_deploymets.*.capo
and produces either 'image.filter.name' or 'image.id'.

- "image.id" is produced if the passed dict contains "os_image_selector" or "image_key"
  - for "os_image_selector", an image matching the selector is searched in .Values.os_images
  - then the image UUID is read from .Values.os_images.<image_key>.openstack_glance_uuid
  - an error is raised if ".Values.os_images" has no matching image (or if openstack_glance_uuid is absent from the entry)
- or else "image.filter.name" is produced if the passed dict contains "image_name"
- an error is raised if the dict contains none of these

It is called, for instance:

{{ include "capo-image" (tuple $envAll ".capo/.control_plane.capo"  (mergeOverwrite (deepcopy .Values.capo) (deepcopy .Values.control_plane.capo))) }}
                                        ^^^^^^^^^^^^^^^^^^^^^^^^^^
                                        used only for error messages

which would produce:

  image:
    id: <openstack-image-uuid>

or:

  image:
    filter:
      name: my-image

*/}}
{{- define "capo-image" -}}
  {{- $envAll := index . 0 -}}
  {{- $context := index . 1 -}}{{/* this is just used to display useful error messages */}}
  {{- $def := index . 2 -}}

  {{- $image_key := tuple $def $envAll.Values $envAll.Values.os_images $context | include "compute-image-key" -}}

  {{- if and $image_key $def.image_name -}}
    {{- fail (printf "%s: both .image_key/.os_image_selector and .image_name are set or inherited, you need to use only one" $context) -}}
  {{- end -}}
image:
  {{ if $image_key -}}
  id: {{ $envAll.Values.os_images
                | dig $image_key ""
                | required (printf "%s: nothing in os_images for image key %s" $context $image_key)
                | dig "openstack_glance_uuid" ""
                | required (printf "%s: no openstack_glance_uuid in os_images.%s" $context $image_key) -}}
  {{ else -}}
  filter:
    name: {{ $def | dig "image_name" "" | required (printf "%s: neither image_key or image_name was specified" $context) -}}
  {{ end -}}
{{- end -}}

{{/*
capo-additional-block-devices

Helper to render the additionalBlockDevices block for CAPO OpenStackMachineTemplate.spec.template.spec.

Usage:
  {{- $additional_volumes := (mergeOverwrite (deepCopy ($envAll.Values.capo.additional_volumes | default dict)) ($specific.capo.additional_volumes | default dict)) }}
  {{ include "capo-additional-block-devices" $additional_volumes | nindent 6 }}
*/}}
{{- define "capo-additional-block-devices" -}}
  {{- $additional_volumes := . | default dict -}}
  {{- if not (empty $additional_volumes) }}
additionalBlockDevices:
    {{- range $vol_name, $vol_def := $additional_volumes }}
      {{- if eq $vol_name "root" }}
        {{- fail (printf "additional_volumes.%s: 'root' is a reserved volume name and cannot be used" $vol_name) }}
      {{- end }}
  - name: {{ $vol_name }}
    sizeGiB: {{ $vol_def.sizeGiB }}
    storage:
      type: {{ (default dict $vol_def.storage).type | default "Volume" }}
      {{- if (default dict $vol_def.storage).volume }}
      volume:
        {{- if (default dict $vol_def.storage.volume).type }}
        type: {{ (default dict $vol_def.storage.volume).type }}
        {{- end }}
        {{- $az := (default dict $vol_def.storage.volume).availabilityZone }}
        {{- if $az }}
          {{- if eq ($az.from | default "Name") "Name" }}
            {{- if not $az.name }}
              {{- fail (printf "additional_volumes.%s: availabilityZone 'name' must be set when 'from' is 'Name'" $vol_name) }}
            {{- end }}
          {{- else if eq $az.from "Machine" }}
            {{- if $az.name }}
              {{- fail (printf "additional_volumes.%s: availabilityZone 'name' must NOT be set when 'from' is 'Machine'" $vol_name) }}
            {{- end }}
          {{- end }}
        availabilityZone:
          from: {{ $az.from | default "Name" }}
          {{- if $az.name }}
          name: {{ $az.name }}
          {{- end }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{- end -}}

{{/*
format-allowed-address-pair-entry

Helper to produce allowedAddressPairs entries for OpenStackMachineTemplateSpec from metallb adress pools

- if input is:

  1.2.3.4-1.2.3.7

  produces:

  - ipAddress: 1.2.3.4
  - ipAddress: 1.2.3.5
  - ipAddress: 1.2.3.6
  - ipAddress: 1.2.3.7

- else:

  1.2.3.4/24

  produces:

  - ipAddress: 1.2.3.4/24

*/}}
{{- define "format-allowed-address-pair-entry" -}}
  {{- if regexMatch "^[0-9.]*-[0-9.]*$" . -}}
    {{- $range := split "-" . }}
    {{- $firstIPBits := split "." $range._0 -}}
    {{- $lastIPBits := split "." $range._1 }}
    {{- range untilStep ($firstIPBits._3 | int) ($lastIPBits._3 | add1 | int) 1 }}
- ipAddress: {{ $firstIPBits._0 }}.{{ $firstIPBits._1 }}.{{ $firstIPBits._2 }}.{{ . }}
    {{- end }}
  {{- else }}
    {{- if regexMatch "^[0-9.]*/[0-9.]*$" . }}
    {{- $ip_range := . }}
- ipAddress: {{ $ip_range }}
    {{- end }}
  {{- end }}
{{- end -}}


{{/*
compute-allowed-address-pair

Generates allowedAddressPairs for OpenStackMachineTemplateSpec.Ports

Its used metallb address pools and extra ip ranges provided by user. In case of CP it also adds cluster VIP.

*/}}
{{- define "compute-allowed-address-pair" -}}
  {{- $envAll := index . 0 -}}
  {{- $nodeType := index . 1 -}}
  {{- $empty := true -}}

  {{- if eq $nodeType "CP" -}}
    {{- $empty = false }}
- ipAddress: {{ $envAll.Values.cluster_virtual_ip }}
  {{- end -}}

  {{- if and $envAll.Values.capo.extra $envAll.Values.capo.extra.allowed_address_pairs }}
    {{- range $envAll.Values.capo.extra.allowed_address_pairs }}
      {{- if .ip }}
        {{- $empty = false }}
- ipAddress: {{ .ip | quote }}
        {{- if .mac }}
  macAddress: {{ .mac | lower | quote }}
        {{- end -}}
      {{- end }}
    {{- end }}
  {{- end }}

  {{- if (or $envAll.Values.metallb.bgp_lbs $envAll.Values.metallb.l2_lbs) }}
    {{- range $address_pool_name, $address_pool := (mergeOverwrite (deepCopy ($envAll.Values.metallb.bgp_lbs.address_pools | default dict)) ($envAll.Values.metallb.l2_lbs.address_pools | default dict) ) }}
      {{- range $address_pool.addresses -}}
        {{- $empty = false }}
        {{ include "format-allowed-address-pair-entry" . }}
      {{- end }}
    {{- end }}
  {{- end }}
  {{- if $empty -}}
    []
  {{- end -}}
{{- end }}
