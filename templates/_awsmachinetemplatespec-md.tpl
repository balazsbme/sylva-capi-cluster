{{- define "AWSMachineTemplateSpec-MD" -}}
iamInstanceProfile: nodes.cluster-api-provider-aws.sigs.k8s.io
instanceType: t3.medium
sshKeyName: capi-server
{{- end }}
