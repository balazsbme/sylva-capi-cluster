{{/*
capo-image

Helper to produce the image.filter.name/image.id specification for a CAPO OpenStackMachineTemplate.spec.template.spec

It reads a dict correponding to merging the different levels
of .capo .control_plane.capo .machine_deployment_defaults.capo, .machine_deploymets.*.capo
and produces either 'image.filter.name' or 'image.id'.

- "image.id" is produced if the passed dict contains "image_key", in that case the ID is read from .Values.os_images.<image_key>.openstack_glance_uuid
  - an error is raised if ".Values.os_images" has no key equal to "image_key", or if the dict for that key has no "openstack_glance_uuid" key
- or else "image.filter.name" is produced if the passed dict contains "image_name"
- an error is raised if the dict contains none of these

It is called, for instance:

{{ include "capo-image" (tuple $envAll ".capo/.control_plane.capo" (mergeOverwrite (deepcopy .Values.capo) (deepcopy .Values.control_plane.capo))) }}

                                        ^ only for error messages

which would produce:

  image:
    filter:
      name: my-image

or:

  image:
    id: <openstack-image-uuid>

*/}}
{{- define "capo-image" -}}
  {{- $envAll := index . 0 -}}
  {{- $context := index . 1 -}}{{/* this is just used to display useful error messages */}}
  {{- $def := index . 2 -}}
  {{- if and $def.image_key $def.image_name -}}
    {{- fail (printf "%s: both .image_key and .image_name are set or inherited, need to choose one (set the other to '')" $context) -}}
  {{- end -}}
image:
  {{ if $def.image_key -}}
  id: {{ $envAll.Values.os_images
                | dig $def.image_key ""
                | required (printf "%s: nothing in os_images for image_key %s" $context $def.image_key)
                | dig "openstack_glance_uuid" ""
                | required (printf "%s: no openstack_glance_uuid in os_images.%s" $context $def.image_key) -}}
  {{ else -}}
  filter:
    name: {{ $def | dig "image_name" "" | required "%s: neither image_key or image_name was specified" -}}
  {{ end -}}
{{- end -}}
