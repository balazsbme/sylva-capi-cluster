
{{- define "get-image-name-OLD" -}}
{{/* 
  if .os_distro is defined returns an image name
  else returns ""

  Should be called like

  {{ include "get-image-name" (tuple .  (mergeOverwrite (deepCopy .Values.capo) (deepCopy .Values.control_plane.capo))) }}
*/}}
{{- $envAll := index . 0 -}}
{{- $def := index . 1 -}}
{{- $k8s := semver "0.0.0" -}}
{{- if (kindIs "slice" $envAll) -}}
{{/* sylva-cai-cluster case */}}
  {{- $envAll := (index $envAll 0) -}}
  {{- $k8s = semver $envAll.k8s_version -}}
{{- else -}}
{{/* sylva-core case */}}
{{- $k8s = semver $envAll.cluster.k8s_version -}}
{{- end -}}
{{- $variant := (contains "rke2" $k8s.Metadata) | ternary "rke2" "kubeadm" -}}
{{- $type := "plain" -}}
{{- $image := "" -}}
{{- if $def.os_distro -}}
  {{- if $def.os_hardened -}}
  {{- $type = "hardened" -}}
  {{- end -}}
  {{- $image = printf "%s-%s-%s-%d-%d-%d" $def.os_distro $type $variant $k8s.Major $k8s.Minor $k8s.Patch -}}
{{- end -}}
{{$image}}
{{- end -}}

{{- define "get-image-name" -}}
{{/* 
  if .os_distro is defined returns an image name
  else returns ""

  Should be called like

  {{ include "get-image-name" (tuple .  (mergeOverwrite (deepCopy .Values.capo) (deepCopy .Values.control_plane.capo))) }}
*/}}
{{- $envAll := index . 0 -}}
{{- $def := index . 1 -}}
{{- $k8s := semver "0.0.0" -}}
{{- if $envAll.k8s_version -}}
{{- $k8s = semver $envAll.k8s_version -}}
{{- else -}}
{{- $k8s = semver $envAll.cluster.k8s_version -}}
{{- end -}}
{{- $variant := (contains "rke2" $k8s.Metadata) | ternary "rke2" "kubeadm" -}}
{{- $type := "plain" -}}
{{- $image := "" -}}
{{- if $def.os_distro -}}
  {{- if $def.os_hardened -}}
  {{- $type = "hardened" -}}
  {{- end -}}
  {{- $image = printf "%s-%s-%s-%d-%d-%d" $def.os_distro $type $variant $k8s.Major $k8s.Minor $k8s.Patch -}}
{{- end -}}
{{$image}}
{{- end -}}