---
{{- define "BaremetalHostSpec" }}
{{- $envAll := index . 0 -}}
{{- $bmh_name := index . 1 -}}
{{- $bmh_spec := index . 2 -}}
{{- if $bmh_spec.description }}
description: {{ $bmh_spec.description }}
{{- end }}
online: {{ $bmh_spec.online }}
externallyProvisioned: {{ $bmh_spec.externallyProvisioned }}
bmc:
  address: {{ $bmh_spec.bmc.address }}
  credentialsName: {{ $bmh_name }}-secret
  disableCertificateVerification: {{ $bmh_spec.bmc.disableCertificateVerification }}
automatedCleaningMode: {{ $bmh_spec.automatedCleaningMode }}
bootMACAddress: {{ $bmh_spec.bootMACAddress }}
bootMode: {{ $bmh_spec.bootMode }}
rootDeviceHints:
  hctl: {{ $bmh_spec.rootDeviceHints.hctl }}
{{- end -}}
