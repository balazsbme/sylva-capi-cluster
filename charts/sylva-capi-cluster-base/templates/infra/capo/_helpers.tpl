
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

{{- define "check-cluster-name" -}}
{{- $envAll := index . 0 -}}
{{- $cluster_name := index . 1 -}}
{{- $verify := index . 2 -}}
{{- if and $verify (not (regexMatch "^[a-zA-Z][a-zA-Z0-9_.-]*$" $cluster_name))}}
  {{- fail (printf "Cluster name '%s' has an unsupported format.It's not allowed to start with a number" $cluster_name ) -}}
{{- end }}
{{- end }}
