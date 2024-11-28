{{- define "cabpk-controlplane-bootstrap-provider" -}}
control-plane-kind: KubeadmControlPlane
control-plane-spec: KubeadmControlPlaneSpec
{{- end -}}

{{- define "cabpk-machinedeployment-bootstrap-provider" -}}
machine-deployment-def: "cabpk-machine-deployment-def-overwrite"
config-template-kind: KubeadmConfigTemplate
config-template-spec: KubeadmConfigTemplateSpec
{{- end -}}

{{- define "cabpk-machine-deployment-def-overwrite" -}}
  {{- $envAll := first . -}}
  {{- $machine_deployment_name := index . 1 -}}
  {{- $machine_deployment_def := index . 2 -}}
  {{- $labels := index . 3 -}}

  {{/*********** Set the default machine_deployments.X.kubeadm to empty dict, if not specifically defined */}}
  {{ if not ($machine_deployment_def.kubeadm) }}
    {{- $_ := set $machine_deployment_def "kubeadm" (dict) -}}    {{/* FIXME  ------------------------------------------------------------------------ */}}
  {{ end }}

  {{- dict "machine-deployment-def" $machine_deployment_def
         "additional-resources" list
    | toJson -}}
{{- end -}}
