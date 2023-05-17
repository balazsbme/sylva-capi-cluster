{{ define "OpenStackMachineTemplateSpec-CP" }}
cloudName: capo_cloud
flavor: {{ .Values.capo.flavor_name }}
identityRef:
  kind: Secret
  name: management-cluster-cloud-config
image: {{ .Values.image }}
sshKeyName: {{ .Values.capo.ssh_key_name }}
serverGroupID: {{ .Values.capo.control_plane_servergroup_id }}
securityGroups:
  - name: default
  - name: capo-cluster-security-group-ctrl-plane-{{ .Values.capo.resources_tag }}
ports:
  - network:
      id: {{ .Values.capo.network_id }}
    allowedAddressPairs:
      - ipAddress: {{ .Values.cluster_external_ip }}
{{ end }}