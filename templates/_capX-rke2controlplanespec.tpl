{{- define "capd-RKE2ControlPlaneSpec" }}
agentConfig:
  # TODO: test a rke2-capd deployment with "cis_profile: cis-1.23" to see what breaks
  # excluding from rke2-capd for now
  # cisProfile: {{ .Values.cis_profile }}
  kubelet:
    extraArgs:
      - "eviction-hard=nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%"
serverConfig:
  tlsSan:
    - localhost
    - 127.0.0.1
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capo-RKE2ControlPlaneSpec" }}
agentConfig:
  cisProfile: {{ .Values.cis_profile }}
  kubelet:
    extraArgs:
      - "provider-id=openstack:///{{`{{ ds.meta_data.uuid }}`}}"
serverConfig: {}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capv-RKE2ControlPlaneSpec" }}
agentConfig:
  cisProfile: {{ .Values.cis_profile }}
  kubelet:
    extraArgs:
      - "--cloud-provider=external"
serverConfig: {}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capm3-RKE2ControlPlaneSpec" }}
registrationMethod: address
registrationAddress: {{ .Values.cluster_external_ip }}
agentConfig:
  cisProfile: {{ .Values.cis_profile }}
  kubelet:
    extraArgs:
      - "provider-id=metal3://{{`{{ ds.meta_data.uuid }}`}}"
  nodeName: {{`'{{ ds.meta_data.local_hostname }}'`}}
preRKE2Commands:
  - netplan apply
  - sleep 30 # fix to give OS time to become ready
  - INSTALL_RKE2_ARTIFACT_PATH=/opt/rke2 INSTALL_RKE2_VERSION={{ .Values.k8s_version }} INSTALL_RKE2_TYPE=server sh /opt/rke2/install.sh
files: []
{{- end }}
