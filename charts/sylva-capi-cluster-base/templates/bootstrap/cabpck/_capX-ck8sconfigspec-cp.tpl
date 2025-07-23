{{- define "capm3-cabpck-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  spec:
    extraKubeletArgs:
      --provider-id: 'metal3://{{`{{ ds.meta_data.providerid }}`}}'
{{- end }}

{{- define "capo-cabpck-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  spec:
    extraKubeletArgs:
      --provider-id: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'
{{- end }}
