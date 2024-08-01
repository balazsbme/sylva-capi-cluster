{{- define "capd-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs: {}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
files: []
{{- end }}

{{- define "capo-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs:
      provider-id: "openstack:///{{`{{ ds.meta_data.uuid }}`}}"
  # TODO: confirm agentConfig.nodeName for CAPO
  # nodeName: {}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
  {{- if eq .Values.agent_config_format "ignition" }}
  - |
    export PROVIDER_ID=$(curl -s -x "" http://169.254.169.254/openstack/latest/meta_data.json| grep -oP "(?<=\"uuid\": \")[a-z0-9\-]*(?=\")")
  - 'export LOCAL_IPV4=$(curl -s -x "" http://169.254.169.254/latest/meta-data/local-ipv4)'
  - 'sed -i "s/{{`{{ ds.meta_data.uuid }}`}}/$PROVIDER_ID/g" /etc/rancher/rke2/config.yaml'
  - 'echo "node-ip: $LOCAL_IPV4" | tee -a /etc/rancher/rke2/config.yaml' 
  {{- end }}
  {{- if not (eq .Values.agent_config_format "ignition" ) }}
  - 'echo "node-ip: {{`"{{ ds.ec2_metadata.local_ipv4  }}"`}}" >> /etc/rancher/rke2/config.yaml'
  {{- end }}
  {{- if .Values.use_custom_rancher_dns_resolver }}
  - | {{ tuple "false" (include "rancher_dns_resolver" .) | include "shell-opensuse-dns" | nindent 4 }}
  {{- else }}
  - | {{ tuple "true" "_unused_" | include "shell-opensuse-dns" | nindent 4 }}
  {{- end }}
files: []
{{- end }}

{{- define "capv-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs:
      cloud-provider: "external"
  nodeName: {{`"{{ ds.meta_data.hostname }}"`}}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/vmware/rke2configtemplate.yaml
files: []
{{- end }}

{{- define "capm3-RKE2ConfigTemplateSpec" }}
agentConfig:
  kubelet:
    extraArgs:
      provider-id: "metal3://{{`{{ ds.meta_data.providerid }}`}}"
  nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}
  {{- if .Values.enable_longhorn }}
  nodeLabels:
    node.longhorn.io/create-default-disk: "config"
  {{- end }}
preRKE2Commands:
  - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
  - |
    if command -v netplan >/dev/null; then
      netplan apply
    elif command -v wicked  >/dev/null; then
      wicked ifreload all
    else
      echo "No network backend found"
    fi
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/metal3/sample-cluster.yaml
  {{- if .Values.use_custom_rancher_dns_resolver }}
  - | {{ tuple "false" (include "rancher_dns_resolver" .) | include "shell-opensuse-dns" | nindent 4 }}
  {{- else }}
  - | {{ tuple "false" .Values.capm3.dns_servers | include "shell-opensuse-dns" | nindent 4 }}
  {{- end }}
  {{- if eq .Values.agent_config_format "ignition" }}
  - |
    if ! mount | grep /mnt > /dev/null; then
    /bin/sh -c "mount -L config-2 /mnt"
    fi
  - |
    export PROVIDER_ID=$(grep -oP "(?<=\"providerid\": \")[a-z0-9\-/]*(?=\")" /mnt/openstack/latest/meta_data.json)
  - |
    export NODENAME==$(grep -oP "(?<=\"name\": \")[a-z0-9\-/]*(?=\")" /mnt/openstack/latest/meta_data.json)
  - |
    export DNS_SERVERS=$(cat /mnt/openstack/latest/network_data.json | tr '{}' '\n'| grep '\"server\"'| sed 's/.*\"server\": \(.*\)\"/\1/' | tr -d '[]"')
  - 'sed -i "s/NETCONFIG_DNS_STATIC_SERVERS=.*/NETCONFIG_DNS_STATIC_SERVERS=\"${DNS_SERVERS}\"/" /etc/sysconfig/network/config'
  - 'sed -i "s/NETCONFIG_DNS_POLICY=.*/NETCONFIG_DNS_POLICY=STATIC/" /etc/sysconfig/network/config'
  - 'netconfig update -f'
  - 'sed -i "s|{{`{{ ds.meta_data.providerid }}`}}|$PROVIDER_ID|g" /etc/rancher/rke2/config.yaml'
  - 'echo "node-name: $NODENAME" | tee -a /etc/rancher/rke2/config.yaml'
  {{- end }}
  {{- if .Values.enable_longhorn }}
  - | {{ include "shell-longhorn-mounts" . | nindent 4 }}
  {{- end }}
files: []
postRKE2Commands: []
{{- end }}
