{{- define "AWSMachineTemplateSpec-MD" -}}
{{- $envAll := index . 0 -}}
{{- $machine_deployment_name := index . 1 -}}
{{- $machine_deployment_def := index . 2 -}}
iamInstanceProfile: nodes.cluster-api-provider-aws.sigs.k8s.io
# instanceType: t3.medium
# sshKeyName: capi-server
sshKeyName: {{ $envAll.Values.capa.ssh_key_name }}
instanceType: {{ $envAll.Values.capa.instance_type }}
{{- end }}
