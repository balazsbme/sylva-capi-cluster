{{- define "AWSMachineTemplateSpec-MD" -}}
{{- $envAll := index . 0 -}}
{{- $machine_capa_specs := index . 1 -}}
iamInstanceProfile: nodes.cluster-api-provider-aws.sigs.k8s.io
#instanceType: {{ pluck "flavor_name" $envAll.Values.capa ($machine_capa_specs | default dict) | last }} # todo
#sshKeyName: {{ $envAll.Values.capa.ssh_key_name }} # todo
instanceType: t3.medium
sshKeyName: terraform-aws3-key
{{- end }}
