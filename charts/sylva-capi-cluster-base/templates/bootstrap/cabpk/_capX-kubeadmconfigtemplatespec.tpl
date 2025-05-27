{{- define "capd-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          kubeletExtraArgs:
            # Source: https://github.com/kubernetes-sigs/cluster-api/blob/main/test/infrastructure/docker/examples/simple-cluster.yaml
            eviction-hard: nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%
          name: {{`'{{ ds.meta_data.name }}'`}}
{{- end }}

{{- define "capo-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          kubeletExtraArgs:
            provider-id: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'
          name: {{`'{{ ds.meta_data.name }}'`}}
      (append)postKubeadmCommands:
        - |
          FILE=/var/lib/kubelet/config.yaml
          KEY=serverTLSBootstrap
          VALUE=true
          if grep -q "^${KEY}:" "$FILE"; then
             sed -i "s/^${KEY}:.*/${KEY}: ${VALUE}/" "$FILE"
          else
             echo "${KEY}: ${VALUE}" >> "$FILE"
          fi
          systemctl restart kubelet
{{- end }}

{{- define "capv-cabpk-configtemplate-resource-overlay" }}
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          kubeletExtraArgs:
            cloud-provider: external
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

{{- define "capm3-cabpk-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}
  
spec:
  template:
    spec:
      joinConfiguration:
        nodeRegistration:
          kubeletExtraArgs:
            provider-id: metal3://{{`{{ ds.meta_data.providerid }}`}}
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
