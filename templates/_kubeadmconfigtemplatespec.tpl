{{- define "KubeadmConfigTemplateSpec" -}}
files:
{{- $kubeadmctfiles := list -}}
{{- if .Values.capi_rancher_import -}}
    {{- $kubeadmctfiles = include "resolv_conf" . | append $kubeadmctfiles -}}
{{- end }}
{{- if (.Values.registry_mirrors | dig "hosts_config" "") -}}
    {{-  $kubeadmctfiles = include "registry_mirrors" . | append $kubeadmctfiles -}}
{{- end }}
{{- if .Values.proxies.http_proxy }}
    {{-  $kubeadmctfiles = include "containerd_proxy_conf" . | append $kubeadmctfiles -}}
{{- end }}
{{- if $kubeadmctfiles }}
    {{- range $kubeadmctfiles -}}
        {{ . | indent 2 }}
    {{- end }}
{{- else }}
        []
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
# except the .Values.capi_rancher_import (DNS client config) scenario, which differs for CAPD (no service restart)
{{- if eq .Values.capi_providers.infra_provider "capd" }}
  {{- if .Values.proxies.http_proxy }}
  - systemctl daemon-reload
  - systemctl restart containerd.service
  {{- else }}
  []
  {{- end }}
{{- else if eq .Values.capi_providers.infra_provider "capo" }}
  - echo "fs.inotify.max_user_watches = 524288" >> /etc/sysctl.conf
  - echo "fs.inotify.max_user_instances = 512" >> /etc/sysctl.conf
  - sysctl --system
  # Remove default mirroring configuration for k8s.gcr.io as it can't coexist with registry config dir
  - sed -i '/k8s.gcr.io/d' /etc/containerd/config.toml
  - grep -q config_path /etc/containerd/config.toml || echo "[plugins.\"io.containerd.grpc.v1.cri\".registry]\n  config_path = \"/etc/containerd/registry.d\"" >>  /etc/containerd/config.toml
  {{- if .Values.capi_rancher_import }}
  - systemctl restart systemd-resolved
  {{- end }}
  {{- if .Values.proxies.http_proxy }}
  - systemctl daemon-reload
  {{- end }}  
  - systemctl restart containerd.service
{{- else if eq .Values.capi_providers.infra_provider "capv" }}
  - hostname {{`"{{ ds.meta_data.hostname }}"`}}
  - echo "::1         ipv6-localhost ipv6-loopback" >/etc/hosts
  - echo "127.0.0.1   localhost" >>/etc/hosts
  - echo "127.0.0.1   {{`{{ ds.meta_data.hostname }}`}}" >>/etc/hosts
  - echo {{`"{{ ds.meta_data.hostname }}"`}} >/etc/hostname
  - update-ca-certificates
  {{- if .Values.capi_rancher_import }}
  - systemctl restart systemd-resolved
  {{- end }}
  {{- if .Values.proxies.http_proxy }}
  - systemctl daemon-reload
  - systemctl restart containerd.service
  {{- end }}
{{- else if eq .Values.capi_providers.infra_provider "capm3" }}
  {{- if or .Values.proxies.http_proxy .Values.capi_rancher_import }}
    {{- if .Values.proxies.http_proxy }}
  - systemctl daemon-reload
  - systemctl restart containerd.service
    {{- end }}
    {{- if .Values.capi_rancher_import }}
  - systemctl restart systemd-resolved
    {{- end }}
  {{- else }}
  []
  {{- end }}
{{- end }}
# TODO: check if all infra providers can use KubeadmConfigTemplate.spec.template.spec.users
{{- if eq .Values.capi_providers.infra_provider "capv" }}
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
