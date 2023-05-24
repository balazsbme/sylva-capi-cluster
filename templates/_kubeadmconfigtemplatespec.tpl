{{- define "KubeadmConfigTemplateSpec" }}
{{- if (.Values.registry_mirrors | dig "hosts_config" "") -}}
files:
{{- include "registry_mirrors" . | indent 2 }}
{{- end }}
joinConfiguration:
  nodeRegistration:
# TODO: check if all infra providers need KubeadmConfigTemplate.spec.template.spec.joinConfiguration.nodeRegistration.criSocket
{{ if eq .Values.capi_providers.infra_provider "capv" }}
    criSocket: /var/run/containerd/containerd.sock
{{ end }}
    kubeletExtraArgs:
{{ if eq .Values.capi_providers.infra_provider "capd" }}
      # https://github.com/kubernetes-sigs/cluster-api/blob/main/test/infrastructure/docker/examples/simple-cluster.yaml
      eviction-hard: nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
      provider-id: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
      cloud-provider: external
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
      # https://github.com/metal3-io/cluster-api-provider-metal3/blob/main/examples/machinedeployment/machinedeployment.yaml
      cloud-provider: baremetal
{{ end }}

{{ if eq .Values.capi_providers.infra_provider "capv" }}
    # https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/415/diffs
    # TODO: check if other infra providers can support the one needed for CAPV
    name: {{`'{{ ds.meta_data.hostname }}'`}}
{{ else }}
    name: {{`'{{ ds.meta_data.name }}'`}}
{{ end }}
preKubeadmCommands:
# TODO: check if all infra providers can agree on same set of KubeadmConfigTemplate.spec.template.spec.preKubeadmCommands
{{ if eq .Values.capi_providers.infra_provider "capd" }}
 []
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
  - echo "fs.inotify.max_user_watches = 524288" >> /etc/sysctl.conf
  - echo "fs.inotify.max_user_instances = 512" >> /etc/sysctl.conf
  - sysctl --system
  # Remove default mirroring configuration for k8s.gcr.io as it can't coexist with registry config dir
  - sed -i '/k8s.gcr.io/d' /etc/containerd/config.toml
  - grep -q config_path /etc/containerd/config.toml || echo "[plugins.\"io.containerd.grpc.v1.cri\".registry]\n  config_path = \"/etc/containerd/registry.d\"" >>  /etc/containerd/config.toml
  - systemctl restart containerd.service
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
  - hostname {{`"{{ ds.meta_data.hostname }}"`}}
  - echo "::1         ipv6-localhost ipv6-loopback" >/etc/hosts
  - echo "127.0.0.1   localhost" >>/etc/hosts
  - echo "127.0.0.1   {{`{{ ds.meta_data.hostname }}`}}" >>/etc/hosts
  - echo {{`"{{ ds.meta_data.hostname }}"`}} >/etc/hostname
  - update-ca-certificates
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
 []
{{ end }}
# TODO: check if all infra providers can use KubeadmConfigTemplate.spec.template.spec.users
{{ if eq .Values.capi_providers.infra_provider "capv" }}
users:
  - name: capv
    sshAuthorizedKeys:
      - ${SSH_KEY}
    sudo: ALL=(ALL) NOPASSWD:ALL
{{ end }}    
{{- if .Values.ntp }}
ntp:
{{ .Values.ntp | toYaml | indent 2 }}
{{- end }}
{{- end }}
