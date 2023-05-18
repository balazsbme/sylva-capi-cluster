{{ define "OpenStackMachineTemplateSpec-MD" }}
cloudName: capo_cloud
flavor: {{ .Values.capo.worker_flavor_name | default .Values.capo.flavor_name }}
identityRef:
  kind: Secret
  name: {{ .Values.capo.identityRef_secret_name }}
image: {{ .Values.worker_machine_image | default .Values.image }}
sshKeyName: {{ .Values.capo.ssh_key_name }}
serverGroupID: {{ .Values.capo.worker_servergroup_id }}
securityGroups:
  - name: default
  - name: {{ .Values.capo.worker_security_group_name }}-{{ .Values.capo.resources_tag }}'
ports:
  - network:
      id: {{ .Values.capo.network_id }}
{{ end }}
