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
      {{ .Values.kubelet_extra_args | toYaml | indent 4 }}
{{ if eq .Values.capi_providers.infra_provider "capd" }}
      # https://github.com/kubernetes-sigs/cluster-api/blob/main/test/infrastructure/docker/examples/simple-cluster.yaml
      eviction-hard: nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
      provider-id: 'openstack:///{{`{{ ds.meta_data.uuid }}`}}'
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
      cloud-provider: external
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
      provider-id: 'metal3:///{{`{{ ds.meta_data.uuid }}`}}'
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
  {{- end }}
  {{- if .Values.proxies }}
   - export HTTP_PROXY={{ .Values.proxies.http_proxy }} HTTPS_PROXY={{ .Values.proxies.https_proxy }} NO_PROXY={{ .Values.proxies.no_proxy }}
   - export http_proxy={{ .Values.proxies.http_proxy }} https_proxy={{ .Values.proxies.https_proxy }} no_proxy={{ .Values.proxies.no_proxy }}
  {{- end }}
  - cat /etc/netplan/50-cloud-init.yaml
  - netplan apply
  - sleep 60
  - ip a
  - ip r
  - apt update
  - apt install -y apt-transport-https ca-certificates curl gnupg lsb-release gpg-agent
  - curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
  - echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu  $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
  - apt  update
  - apt install -y containerd.io
  - mkdir -p /etc/containerd
  - containerd config default | sudo tee /etc/containerd/config.toml
  - cat /etc/systemd/system/containerd.service.d/proxy.conf
  - systemctl daemon-reload && systemctl restart containerd.service
  - echo "fs.inotify.max_user_watches = 524288" >> /etc/sysctl.conf
  - echo "fs.inotify.max_user_instances = 512" >> /etc/sysctl.conf
  - echo 1 > /proc/sys/net/ipv4/ip_forward
  - modprobe br_netfilter
  - echo '1' > /proc/sys/net/bridge/bridge-nf-call-iptables·
  - sysctl --system
  # Remove default mirroring configuration for k8s.gcr.io as it can't coexist with registry config dir
  - sed -i '/k8s.gcr.io/d' /etc/containerd/config.toml
  - grep -q config_path /etc/containerd/config.toml || echo "[plugins.\"io.containerd.grpc.v1.cri\".registry]\n  config_path = \"/etc/containerd/registry.d\"" >>  /etc/containerd/config.toml
  - systemctl restart containerd.service
  - curl -s https://packages.cloud.google.com/apt/doc/apt-key.gpg | sudo -E apt-key add -
  - |
    cat <<EOF | sudo tee /etc/apt/sources.list.d/kubernetes.list
    deb https://apt.kubernetes.io/ kubernetes-xenial main
    EOF
  - apt update
  - apt install -qy kubelet=${KUBEADM_VERSION} kubeadm=${KUBEADM_VERSION} kubectl=${KUBEADM_VERSION}
  - apt-mark hold kubelet kubeadm kubectl
{{- end }}
# TODO: check if all infra providers can use KubeadmConfigTemplate.spec.template.spec.users
{{- range $_, $user := .Values.users }}
users:
  - name: {{ $user.name }}
    sshAuthorizedKeys:
      {{- range $_, $key := $user.ssh_keys }}
      - {{ $key }}
      {{- end }}
    sudo: ALL=(ALL) NOPASSWD:ALL
{{- end }}
{{- if .Values.ntp }}
ntp:
{{ .Values.ntp | toYaml | indent 2 }}
{{- end }}
{{- end }}
