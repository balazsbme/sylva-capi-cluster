{{- define "capm3-cabpck-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

spec:
  template:
    spec:
      extraKubeletArgs:
        --provider-id: 'metal3://{{`{{ ds.meta_data.providerid }}`}}'

{{- end }}

{{- define "capo-cabpck-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

spec:
  template:
    spec:
      extraKubeletArgs:
        --provider-id: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'

{{- end }}
