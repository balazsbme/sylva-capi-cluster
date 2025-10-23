{{- define "capd-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          name: {{`'{{ ds.meta_data.name }}'`}}
{{- end }}

{{- define "capo-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          (append)kubeletExtraArgs:
            - name: provider-id
              value: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'
          name: {{`'{{ ds.meta_data.name }}'`}}
{{- end }}

{{- define "capv-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          (append)kubeletExtraArgs:
            - name: cloud-provider
              value: external
          name: {{`'{{ ds.meta_data.hostname }}'`}}
          criSocket: /var/run/containerd/containerd.sock
      (append)preKubeadmCommands:
        - hostname {{`"{{ ds.meta_data.hostname }}"`}}
        - echo "::1         ipv6-localhost ipv6-loopback" >/etc/hosts
        - echo "127.0.0.1   localhost" >>/etc/hosts
        - echo "127.0.0.1   {{`{{ ds.meta_data.hostname }}`}}" >>/etc/hosts
        - echo {{`"{{ ds.meta_data.hostname }}"`}} >/etc/hostname
        - update-ca-certificates
{{- end }}

{{- define "capone-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          (append)kubeletExtraArgs:
            - name: cloud-provider
              value: external
{{- end }}

{{- define "capm3-cabpk-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}
  
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          (append)kubeletExtraArgs:
            - name: provider-id
              value: metal3://{{`{{ ds.meta_data.providerid }}`}}
            - name: node-labels
              value: "metal3.io/uuid={{`{{ ds.meta_data.uuid }}`}}"
          name: {{`'{{ ds.meta_data.name }}'`}}
      (append)preKubeadmCommands:
        - hostname {{`"{{ ds.meta_data.local_hostname }}"`}}
        - | {{ tuple "false" $envAll.Values.capm3.dns_servers | include "shell-opensuse-dns" | nindent 10 }}
        {{- if $envAll.Values.enable_longhorn }}
        - | {{ include "shell-longhorn-mounts" $envAll | nindent 10 }}
        {{- end }}
      (append)postKubeadmCommands:
        - | {{ include "clean-ironic-efi-boot-options" . | nindent 10 }}
{{- end }}
