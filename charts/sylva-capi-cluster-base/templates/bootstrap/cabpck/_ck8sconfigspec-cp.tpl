{{- define "CK8sControlPlane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

  {{- $kubeletExtraArgs := list -}}
  {{- $kubeletExtraArgs = mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (deepCopy $envAll.Values.control_plane.kubelet_extra_args) (deepCopy (tuple $envAll "kubelet_extra_args" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) -}}

  {{- $controlPlane_additional_commands := deepCopy (tuple $envAll "additional_commands" $controlplane_def.node_class | include "get_node_class_argument" | fromYaml) -}}
  {{- $cp_additional_commands := dict -}}
  {{- if $controlplane_def.additional_commands }}
    {{- tuple $cp_additional_commands $controlplane_def.additional_commands $controlPlane_additional_commands | include "merge-append" }}
  {{- end }}

spec:
  version: {{ $envAll.Values.k8s_version }}
  replicas: {{ $controlplane_def.control_plane_replicas }}
  machineTemplate:
    nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
    nodeDrainTimeout: {{ $envAll.Values.nodeDrainTimeout }}
    nodeVolumeDetachTimeout: {{ $envAll.Values.nodeVolumeDetachTimeout }}
    infrastructureTemplate:
      apiVersion: {{ include "getApiVersion" $controlplane_def.machinetemplate_resource_kind }}
      kind: {{ $controlplane_def.machinetemplate_resource_kind }}
      name: {{ $controlplane_def.machinetemplate_resource_name }}
  spec:
    localPath: /capi/snap-binaries
    airGapped: {{ $envAll.Values.air_gapped }}
    additionalUserData:
      users: | {{ mergeOverwrite (deepCopy ($envAll.Values.ck8s | default dict)) (deepCopy ($controlplane_def.ck8s | default dict)) | dig "users" list | toYaml | nindent 8 }}
    initConfig:
      enableDefaultNetwork: false
      enableDefaultLocalStorage: false
      enableDefaultMetricsServer: false
      enableDefaultLoadBalancer: false
      enableDefaultIngress: false
      enableDefaultGateway: false
      enableDefaultDNS: true
    extraKubeletArgs:
      {{- if (ne (len $kubeletExtraArgs) 0) }}
        {{- range $key, $value := $kubeletExtraArgs }}
          {{- if (ne $key "eviction-hard") }}
            {{- $keyVal := printf "--%s: '%s'" ($key | toString) ($value | toString) }}
            {{- $keyVal | nindent 6 }}
          {{- end }}
        {{- end }}
      {{- end }}
    controlPlane:
      {{- if $envAll.Values.kubeapiserver_extra_args }}
      extraKubeAPIServerArgs:
      {{- range $key, $value := $envAll.Values.kubeapiserver_extra_args }}
        {{- $keyVal := printf "--%s: '%s'" $key ($value | quote) }}
        {{- $keyVal | nindent 8 }}
      {{- end }}
      {{- end }}
      {{- if $envAll.Values.cluster_api_cert_extra_SANs }}
      extraSANs: {{ $envAll.Values.cluster_api_cert_extra_SANs | toYaml | nindent 6 }}
      {{- end }}
    nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}
    files:
    {{ $ck8sfiles := list }}
    {{- $ck8sfiles = include "kubernetes_ck8s_vip_rbac" $envAll | append $ck8sfiles }}
    {{- $ck8sfiles = include "kubernetes_ck8s_vip_daemon_set" $envAll | append $ck8sfiles }}
    {{- if $ck8sfiles -}}
      {{- range $ck8sfiles }}
      {{ . | nindent 4 }}
    {{- end }}
    {{- else }}
      []
    {{- end }}

    {{- if $envAll.Values.proxies.http_proxy }}
    httpProxy: {{ $envAll.Values.proxies.http_proxy }}
    httpsProxy: {{ $envAll.Values.proxies.https_proxy }}
    noProxy: {{ $envAll.Values.proxies.no_proxy }}
    {{- end }}

    preRunCommands:
    {{- if $envAll.Values.proxies.http_proxy }}
    - systemctl restart snapd
    {{- end }}
    {{- if and (eq $envAll.Values.cni.default_provider "cilium") (ne $envAll.Values.capi_providers.infra_provider "capd") }}
    - echo 'net.ipv4.conf.all.route_localnet = 1' | sudo tee /etc/sysctl.d/99-route-localnet.conf
    - sysctl -p /etc/sysctl.d/99-route-localnet.conf
    {{- end }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ include "shell-longhorn-mounts" $envAll | nindent 6 }}
    {{- end }}
    - | {{ tuple $envAll $envAll.Values.control_plane.node_class | include "get_node_class_grub_command" | nindent 6 }}
    - | {{ include "kernel-inotify-limits" . | nindent 6 }}
    {{- if $cp_additional_commands.pre_bootstrap_commands }}
      {{- $cp_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
    {{- end }}

    postRunCommands:
    - ln -s /etc/kubernetes/admin.conf /etc/kubernetes/kube-vip.admin.conf
    - while ! k8s kubectl apply -f /etc/kubernetes/manifests/kube-vip-rbac.yaml ; do sleep 10; done
    - while ! k8s kubectl apply -f /etc/kubernetes/manifests/kube-vip.yaml ; do sleep 10; done
    {{- $kubectl_command := "/snap/k8s/current/bin/kubectl --kubeconfig /etc/kubernetes/kubelet.conf" }}
    - | {{ tuple $kubectl_command | include "check-node-exists" | nindent 6 }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ tuple $controlplane_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 6 }}
    {{- end }}
    {{- if $cp_additional_commands.post_bootstrap_commands }}
      {{ $cp_additional_commands.post_bootstrap_commands | toYaml | nindent 4 }}
    {{- end }}

{{ include "control-plane-rollout-strategy" $envAll | indent 2 }}
{{- end }}

