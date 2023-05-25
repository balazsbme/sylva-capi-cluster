{{ define "OpenStackMachineTemplateSpec-MD" }}
cloudName: capo_cloud
flavor: {{ .Values.capo.worker_flavor_name | default .Values.capo.flavor_name }}
identityRef:
  kind: Secret
  name: {{ .Values.name }}-cloud-config
image: {{ .Values.worker_machine_image | default .Values.image }}
sshKeyName: {{ .Values.capo.ssh_key_name }}
serverGroupID: {{ .Values.capo.worker_servergroup_id }}
securityGroups:
  - name: default
  - name: {{ .Values.capo.worker_security_group_name }}
ports:
  - network:
      id: {{ .Values.capo.network_id }}
{{ if .Values.capo.additional_networks.virtio_network_id }}
  - network:
      id: {{ .Values.capo.additional_networks.virtio_network_id }}
    vnicType: "normal"
{{ else if .Values.capo.additional_networks.direct_network_id }}
  - network:
      id: {{ .Values.capo.additional_networks.direct_network_id }}
    vnicType: "direct"
{{ end }}
{{ if .Values.capo.rootVolume }}
rootVolume:
  diskSize: {{ .Values.capo.rootVolume.diskSize | quote }}
  volumeType: {{ .Values.capo.rootVolume.volumeType }}
{{ end }}
{{ end }}
