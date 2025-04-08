{{- define "capm3-cabpck-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  spec:
    (append)extraKubeletArgs:
      --provider-id: 'metal3://{{`{{ ds.meta_data.providerid }}`}}'
{{- end }}
