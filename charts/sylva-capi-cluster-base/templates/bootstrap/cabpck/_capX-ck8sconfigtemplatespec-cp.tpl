{{- define "capm3-cabpck-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

spec:
  template:
    spec:
      (append)extraKubeletArgs:
        --provider-id: 'metal3://{{`{{ ds.meta_data.providerid }}`}}'

{{- end }}
