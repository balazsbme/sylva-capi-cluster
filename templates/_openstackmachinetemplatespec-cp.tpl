{{ define "OpenStackMachineTemplateSpec-CP" }}
cloudName: capo_cloud
flavor: {{ .Values.capo.flavor_name }}
identityRef:
  kind: Secret
  name: {{ .Values.name }}-cloud-config
image: {{ .Values.image }}
sshKeyName: {{ .Values.capo.ssh_key_name }}
serverGroupID: {{ .Values.capo.control_plane_servergroup_id }}
securityGroups:
  - name: default
  - name: {{ .Values.capo.control_plane_security_group_name }}
ports:
  - network:
      id: {{ .Values.capo.network_id }}
    allowedAddressPairs:
      - ipAddress: {{ .Values.cluster_external_ip }}
{{ end }}
+{{ if .Values.capo.rootVolume }}
+rootVolume:
+  diskSize: {{ .Values.capo.rootVolume.diskSize | quote }}
+  volumeType: {{ .Values.capo.rootVolume.volumeType }}
+{{ end }}
