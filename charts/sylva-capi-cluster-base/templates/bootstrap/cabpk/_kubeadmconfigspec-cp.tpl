{{- define "KubeadmControlPlane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

{{- if and (eq $envAll.Values.cni.default_provider "cilium") $envAll.Values.cni.cilium.helm_values.kubeProxyReplacement }}
metadata:
  annotations:
    controlplane.cluster.x-k8s.io/skip-kube-proxy: ""
{{- end }}

spec:
  replicas: {{ $controlplane_def.control_plane_replicas }}
  version: {{ $envAll.Values.k8s_version }}
  machineTemplate:
    nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
    infrastructureRef:
      apiVersion: {{ include "getApiVersion" $controlplane_def.machinetemplate_resource_kind }}
      kind: {{ $controlplane_def.machinetemplate_resource_kind }}
      name: {{ $controlplane_def.machinetemplate_resource_name }}
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        taints: {{ $envAll.Values.control_plane.kubeadm.nodeRegistration.taints | toYaml | nindent 10 }}
        kubeletExtraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (deepCopy $envAll.Values.control_plane.kubelet_extra_args) | include "quote-dict-values" |  nindent 10 }}
      {{- if eq $envAll.Values.cni.default_provider "cilium" }}
        {{- if eq $envAll.Values.capi_providers.infra_provider "capd" }}
      localAPIEndpoint:
        advertiseAddress: "127.0.0.1"
        bindPort: 6443
        {{- end }}
        {{- if $envAll.Values.cni.cilium.helm_values.kubeProxyReplacement }}
      skipPhases:
        - addon/kube-proxy
        {{- end }}
      {{- end }}
    joinConfiguration:
      nodeRegistration:
        taints: {{ $envAll.Values.control_plane.kubeadm.nodeRegistration.taints | toYaml | nindent 10 }}
        kubeletExtraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (deepCopy $envAll.Values.control_plane.kubelet_extra_args) | include "quote-dict-values" | nindent 10 }}
    clusterConfiguration:
      apiServer:
        {{- if and (eq $envAll.Values.cni.default_provider "cilium") (eq $envAll.Values.capi_providers.infra_provider "capd") }}
        advertiseAddress: "127.0.0.1"
        bindPort: 6443
        extraArgs:
          bind-address: "127.0.0.1"
        {{- end }}
        extraArgs: {{ ($envAll.Values.kubeapiserver_extra_args | default dict) | include "quote-dict-values" | nindent 10 }}
        certSANs: {{ ($envAll.Values.cluster_api_cert_extra_SANs | default list) }}
      {{- if $envAll.Values.etcd }}
      etcd:
        local:
          extraArgs:
          {{- range $key, $value := $envAll.Values.etcd }}
            {{ $key }}: {{ $value | quote }}
          {{ end -}}
      {{- end }}
    {{- if $envAll.Values.ntp }}
    ntp: {{ $envAll.Values.ntp | toYaml | nindent 6 }}
    {{- end }}
    preKubeadmCommands:
      {{- if eq $envAll.Values.cni.default_provider "cilium" }}
      - sysctl -w net.ipv4.conf.all.route_localnet=1
        {{- if eq $envAll.Values.capi_providers.infra_provider "capd" }}
      - /opt/sylva/bin/kube-api-vip-dnat.sh
        {{- end }}
      {{- end }}
      {{- if (include "k8s-version-match" (tuple ">=1.29.0" $envAll.Values.k8s_version)) }}
      - |
        if [ -f "/run/kubeadm/kubeadm.yaml" ]; then
          # kubeadm.yaml is present only on 1st node as it is used during kubeadm init process which requires super-admin.conf permissions while others use kubeadm-join-config.yaml file which requires admin.conf permissions
          ln -s /etc/kubernetes/super-admin.conf /etc/kubernetes/kube-vip.admin.conf
        else
          ln -s /etc/kubernetes/admin.conf /etc/kubernetes/kube-vip.admin.conf
        fi
      {{- end }}
      {{- include "kubeadm-alias-commands" (tuple "cp") | nindent 6 }}
      - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
      - | {{ include "kernel-inotify-limits" . | nindent 8 }}
      - | {{ include "containerd-config.toml-registry-config" . | nindent 8 }}
      - /opt/sylva/bin/sylva-update-ca.sh
      - | {{ include "host-entries" $envAll.Values | nindent 8 }}
    {{- if $controlplane_def.additional_commands.pre_bootstrap_commands }}
    additional_preKubeadmCommands:
      {{- $controlplane_def.additional_commands.pre_bootstrap_commands | toYaml | nindent 6 }}
    {{- end }}
    files:
    {{ $kubeadmcpfiles := list }}
    {{- if or (eq $envAll.Values.capi_providers.infra_provider "capo") (eq $envAll.Values.capi_providers.infra_provider "capv") (eq $envAll.Values.capi_providers.infra_provider "capone") (eq $envAll.Values.capi_providers.infra_provider "capm3") }}
        {{- $kubeadmcpfiles = include "kubernetes_kubeadm_vip" $envAll | append $kubeadmcpfiles }}
    {{- end }}
    {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
        {{- $kubeadmcpfiles = include "registry_mirrors" (tuple $envAll "") | append $kubeadmcpfiles  -}}
    {{- end }}
    {{- if $envAll.Values.proxies.http_proxy }}
        {{-  $kubeadmcpfiles = include "containerd_proxy_conf" $envAll | append $kubeadmcpfiles -}}
    {{- end }}
    {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) (deepCopy $envAll.Values.control_plane.additional_files) }}
    {{- if $additional_files }}
        {{- $kubeadmcpfiles = tuple . $additional_files | include "additional_files" | append $kubeadmcpfiles -}}
    {{- end }}
    {{- $kubeadmcpfiles = include "additional_ca" $envAll.Values | append $kubeadmcpfiles -}}
    {{- if  and (eq $envAll.Values.cni.default_provider "cilium") (eq $envAll.Values.capi_providers.infra_provider "capd") }}
        {{- $kubeadmcpfiles = include "kubernetes_api_rule" $envAll | append $kubeadmcpfiles -}}
    {{- end }}
    {{- if $kubeadmcpfiles -}}
      {{- range $kubeadmcpfiles -}}
        {{ . | nindent 6 }}
      {{- end }}
    {{- else }}
        []
    {{- end }}
    postKubeadmCommands:
      - set -e
      {{- if $envAll.Values.enable_longhorn }}
        {{- $kubectl_command := "kubectl --kubeconfig /etc/kubernetes/admin.conf" }}
      - | {{ tuple $controlplane_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 8 }}
      {{- end }}
    {{- if $controlplane_def.additional_commands.post_bootstrap_commands }}
    additional_postKubeadmCommands:
      {{- $controlplane_def.additional_commands.post_bootstrap_commands | toYaml | nindent 6 }}
    {{- end }}
    users: {{ mergeOverwrite (deepCopy $envAll.Values.kubeadm) (deepCopy $controlplane_def.kubeadm) | dig "users" list | toYaml | nindent 6 }}
  {{ include "control-plane-rollout-strategy" $envAll | nindent 2 }}
{{- end }}

{{/* Move additional commands to the end of command lists */}}
{{- define "cabpk-post-controlplane-resource" -}}
  {{- $_ := concat .spec.kubeadmConfigSpec.preKubeadmCommands (.spec.kubeadmConfigSpec.additional_preKubeadmCommands | default list) | set .spec.kubeadmConfigSpec "preKubeadmCommands"  -}}
  {{- $_ := unset .spec.kubeadmConfigSpec "additional_preKubeadmCommands" -}}

  {{- $_ := concat .spec.kubeadmConfigSpec.postKubeadmCommands (.spec.kubeadmConfigSpec.additional_postKubeadmCommands | default list) | set .spec.kubeadmConfigSpec "postKubeadmCommands"  -}}
  {{- $_ := unset .spec.kubeadmConfigSpec "additional_postKubeadmCommands" -}}
{{- end -}}
