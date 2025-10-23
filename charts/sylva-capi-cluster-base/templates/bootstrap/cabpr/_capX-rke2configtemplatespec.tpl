{{- define "capd-cabpr-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

spec:
  template:
    spec:
      (append)preRKE2Commands:
        - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
{{- end }}

{{- define "capo-cabpr-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

spec:
  template:
    spec:
      agentConfig:
        kubelet:
          extraArgs:
            provider-id: "openstack:///{{`{{ ds.meta_data.uuid }}`}}"
        # TODO: confirm agentConfig.nodeName for CAPO
        # nodeName: {}
      (append)preRKE2Commands:
        - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
        {{- if eq $envAll.Values.agent_config_format "ignition" }}
        - |
          export PROVIDER_ID=$(curl -s -x "" http://169.254.169.254/openstack/latest/meta_data.json| grep -oP "(?<=\"uuid\": \")[a-z0-9\-]*(?=\")")
        - 'export LOCAL_IPV4=$(curl -s -x "" http://169.254.169.254/latest/meta-data/local-ipv4)'
        - 'sed -i "s/{{`{{ ds.meta_data.uuid }}`}}/$PROVIDER_ID/g" /etc/rancher/rke2/config.yaml'
        - 'echo "node-ip: $LOCAL_IPV4" | tee -a /etc/rancher/rke2/config.yaml'
        {{- else }}
        - 'echo "node-ip: {{`"{{ ds.ec2_metadata.local_ipv4  }}"`}}" >> /etc/rancher/rke2/config.yaml'
        {{- end }}
{{- end }}

{{- define "capv-cabpr-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

spec:
  template:
    spec:
      agentConfig:
        kubelet:
          extraArgs:
            cloud-provider: "external"
        nodeName: {{`"{{ ds.meta_data.hostname }}"`}}
      (append)preRKE2Commands:
        - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
        - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/vmware/rke2configtemplate.yaml
{{- end }}

{{- define "capone-cabpr-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

spec:
  template:
    spec:
      agentConfig:
        kubelet:
          extraArgs:
            cloud-provider: "external"
      (append)preRKE2Commands:
        - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
        - (RETRY=60; while ! nslookup get.rke2.io; do ((--RETRY)) || break; sleep 5; done)
{{- end }}

{{- define "capm3-cabpr-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machinedeployment_def := index . 1 -}}

spec:
  template:
    spec:
      agentConfig:
        kubelet:
          extraArgs:
            provider-id: "metal3://{{`{{ ds.meta_data.providerid }}`}}"
        nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}
        nodeLabels:
          metal3.io/uuid: "{{`{{ ds.meta_data.uuid }}`}}"
        {{- if $envAll.Values.enable_longhorn }}
          node.longhorn.io/create-default-disk: "config"
        {{- end }}
      (append)preRKE2Commands:
        - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
        {{- if eq $envAll.Values.agent_config_format "ignition" }}
        - | {{ include "rke2-configdrive-ignition" $envAll | nindent 10 }}
        {{- end }}
        {{- if ne $envAll.Values.agent_config_format "ignition" }}
        - | {{ tuple "false" $envAll.Values.capm3.dns_servers | include "shell-opensuse-dns" | nindent 10 }}
        {{- end }}
        {{- if $envAll.Values.enable_longhorn }}
        - | {{ include "shell-longhorn-mounts" $envAll | nindent 10 }}
        {{- end }}
      (append)postRKE2Commands:
        - | {{ include "clean-ironic-efi-boot-options" . | nindent 10 }}
{{- end }}
