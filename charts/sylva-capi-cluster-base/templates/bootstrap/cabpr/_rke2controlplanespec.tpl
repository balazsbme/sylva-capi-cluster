{{- define "RKE2ControlPlane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  {{- $osdetail := include "get-os-details" (tuple $envAll ".<infra>/.control_plane.<infra>" $control_plane_def) | fromYaml -}}

  {{- $controlPlane_additional_commands := deepCopy (tuple $envAll "additional_commands" $control_plane_def.node_class | include "get_node_class_argument" | fromYaml) -}}
  {{- $cp_additional_commands := dict -}}
  {{- if $control_plane_def.additional_commands }}
    {{- tuple $cp_additional_commands $control_plane_def.additional_commands $controlPlane_additional_commands | include "merge-append" }}
  {{- end }}

  {{- $reserved_system_cores := tuple $envAll "kernel_cmdline" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml | dig "reserved_system_cores" 0 -}}

{{- if $envAll.Values.rke2.enableLoadBalancerExclusion }}
metadata:
  annotations:
    rke2.controlplane.cluster.x-k8s.io/load-balancer-exclusion: "true"
{{- end }}

spec:
  version: {{ $envAll.Values.k8s_version }}
  replicas: {{ $control_plane_def.control_plane_replicas }}
  machineTemplate:
    nodeDeletionTimeout: {{ $envAll.Values.nodeDeletionTimeout }}
    nodeDrainTimeout: {{ $envAll.Values.nodeDrainTimeout }}
    nodeVolumeDetachTimeout: {{ $envAll.Values.nodeVolumeDetachTimeout }}
    infrastructureRef:
      apiVersion: {{ include "getApiVersion" $control_plane_def.machinetemplate_resource_kind }}
      kind: {{ $control_plane_def.machinetemplate_resource_kind }}
      name: {{ $control_plane_def.machinetemplate_resource_name }}
  agentConfig:
  {{- if $envAll.Values.cis_profile }}
    cisProfile: {{ $envAll.Values.cis_profile }}
  {{- end }}
    format: {{ $envAll.Values.agent_config_format }}
    additionalUserData:
      config: |{{ mergeOverwrite (deepCopy $envAll.Values.rke2.additionalUserData.config) (deepCopy $envAll.Values.control_plane.rke2.additionalUserData.config) | toYaml | nindent 8 }}
      strict: {{ pluck "strict" $envAll.Values.rke2.additionalUserData $envAll.Values.control_plane.rke2.additionalUserData | last | default false | toYaml }}
    nodeLabels: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeLabels | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeLabels | default dict)) (deepCopy (tuple $envAll "nodeLabels" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 6 }}
    nodeAnnotations: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeAnnotations | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeAnnotations | default dict)) (deepCopy (tuple $envAll "nodeAnnotations" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 6 }}
    airGapped: {{ $envAll.Values.air_gapped }}
    nodeTaints: {{ mergeOverwrite (deepCopy ($envAll.Values.rke2.nodeTaints | default dict )) (deepCopy ($envAll.Values.control_plane.rke2.nodeTaints | default dict)) (deepCopy (tuple $envAll "nodeTaints" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | toYaml | nindent 6 }}
    kubelet:
      extraArgs: {{ mergeOverwrite (dict "config" "kubelet-configuration-file.yaml") (deepCopy ($envAll.Values.kubelet_extra_args | default dict )) (deepCopy ($envAll.Values.control_plane.kubelet_extra_args | default dict )) (deepCopy (tuple $envAll "kubelet_extra_args" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml)) | include "quote-dict-values" | nindent 8 }}
    {{- if $envAll.Values.ntp }}
    ntp: {{ $envAll.Values.ntp | toYaml | nindent 8 }}
    {{- end }}
    {{- if $envAll.Values.rke2.systemDefaultRegistry }}
    systemDefaultRegistry: {{ $envAll.Values.rke2.systemDefaultRegistry }}
    {{- end }}
  serverConfig:
    cni: none
    disableComponents:
      pluginComponents:
        - rke2-ingress-nginx
        - rke2-coredns
        - rke2-metrics-server
      {{- if and (eq $envAll.Values.cni.default_provider "cilium") $envAll.Values.cni.cilium.helm_values.kubeProxyReplacement }}
      kubernetesComponents:
        - kubeProxy
      {{- end }}
    tlsSan: {{ $envAll.Values.cluster_api_cert_extra_SANs | default list | toYaml | nindent 6 }}
    etcd:
      exposeMetrics: true
      {{- if $envAll.Values.etcd }}
      customConfig:
        extraArgs:
        {{- range $key, $value := $envAll.Values.etcd }}
          - {{ $key }}={{ $value }}
        {{ end -}}
      {{- end }}
      {{- if $envAll.Values.control_plane.rke2.backupConfig }}
      backupConfig: {{ include "rke2-backup-config" $envAll | nindent 8 }}
      {{- end }}
    {{- if $envAll.Values.kubeapiserver_extra_args }}
    kubeAPIServer:
      extraArgs:
      {{- range $key, $val := $envAll.Values.kubeapiserver_extra_args }}
        - {{ $key }}={{ $val }}
      {{ end -}}
    {{- end }}
  preRKE2Commands:
    - set -e
    {{- if and (eq $envAll.Values.cni.default_provider "cilium") (ne $envAll.Values.capi_providers.infra_provider "capd") }}
    - echo 'net.ipv4.conf.all.route_localnet = 1' | sudo tee /etc/sysctl.d/99-route-localnet.conf
    - sysctl -p /etc/sysctl.d/99-route-localnet.conf
    {{- end }}
    - | {{ tuple $envAll $envAll.Values.control_plane.node_class | include "get_node_class_grub_command" | nindent 6 }}
    {{- if $envAll.Values.proxies.http_proxy }}
    - export HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
    - export HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
    - export NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
    {{- end }}
    {{- if eq $envAll.Values.agent_config_format "cloud-config" }}
    - | {{ include "kernel-inotify-limits" . | nindent 6 }}
      {{- if ne ($reserved_system_cores | int) 0 }}
    - /opt/sylva/bin/kubelet-cpu-isol-update.sh &
      {{- end }}
    {{- include "rke2-alias-commands" (tuple "cp") | nindent 4 }}
    {{- else }}
    - shopt -s expand_aliases
    - alias kubectl="KUBECONFIG=/var/lib/rancher/rke2/agent/kubelet.kubeconfig /var/lib/rancher/rke2/bin/kubectl"
    {{- end }}
    {{/*
    Verify if the local binaries are the same version as the requested one and delete the installer if they are not
    */}}
    - | {{- include "check-rke2-version" $envAll | nindent 6 }}
    {{/*
    Install service that exposes api on the VIP (except on capd where it is not defined)
    */}}
    {{- if not (eq $envAll.Values.capi_providers.infra_provider "capd") }}
    - systemctl enable --now kube-api-vip-dnat.service
    {{- end }}
    - /opt/sylva/bin/sylva-update-ca.sh
    - | {{ include "host-entries" $envAll.Values | nindent 8 }}
  {{- if $cp_additional_commands.pre_bootstrap_commands }}
  additional_preRKE2Commands:
    {{- $cp_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  gzipUserData: {{ $envAll.Values.rke2.gzipUserData | default false }}
  files:
  {{ $rke2cpfiles := list }}
  {{- $rke2cpfiles = include "rke2-kubelet-config-file" (tuple $envAll "kubelet_config_file_options" $envAll.Values.control_plane.node_class | include "get_node_class_argument" | fromYaml) | append $rke2cpfiles -}}
  {{- $rke2cpfiles = include "sylva-manifests-install" $envAll | append $rke2cpfiles -}}
  {{ if ne ($reserved_system_cores | int) 0 -}}
    {{- $rke2cpfiles = include "kubelet-cpu-isol-update" $envAll | append $rke2cpfiles -}}
    {{- $rke2cpfiles = include "define_isolated_cpus" $envAll | append $rke2cpfiles -}}
  {{- end }}
  {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
      {{- $rke2cpfiles = include "registry_mirrors" (tuple $envAll "") | append $rke2cpfiles  -}}
  {{- end }}
  {{- if $envAll.Values.proxies.http_proxy }}
      {{- $rke2cpfiles = include "rke2_server_containerd_proxy" $envAll | append $rke2cpfiles -}}
      {{- $rke2cpfiles = include "rke2_agent_containerd_proxy" $envAll | append $rke2cpfiles -}}
  {{- end }}
  {{- $rke2cpfiles = include "rke2_helm_repo_ca_pem_file" $envAll | append $rke2cpfiles  -}}
  {{- if or (eq $envAll.Values.capi_providers.infra_provider "capo") (eq $envAll.Values.capi_providers.infra_provider "capv") (eq $envAll.Values.capi_providers.infra_provider "capone") (eq $envAll.Values.capi_providers.infra_provider "capm3") }}
      {{- $rke2cpfiles = include "kubernetes_rke2_metallb" $envAll | append $rke2cpfiles  -}}
      {{- $rke2cpfiles = include "kubernetes_rke2_vip" $envAll | append $rke2cpfiles  -}}
      {{- $rke2cpfiles = include "kubernetes_rke2_api_vip_svc" $envAll | append $rke2cpfiles  -}}
      {{- $rke2cpfiles = include "kubernetes_rke2_api_vip_rule" $envAll | append $rke2cpfiles  -}}
      {{- $rke2cpfiles = include "rke2_config_toml" $envAll | append $rke2cpfiles  -}}
  {{- if (eq $envAll.Values.cni.default_provider "calico") }}
      {{- $rke2cpfiles = include "rke2_calico_helm_charts" $envAll | append $rke2cpfiles -}}
  {{- else }}
      {{- $rke2cpfiles = include "rke2_cilium_helm_charts" $envAll | append $rke2cpfiles -}}
  {{- end }}
      {{- $rke2cpfiles = include "rke2_coredns_helm_chart" $envAll | append $rke2cpfiles -}}
  {{- end }}
  {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) (deepCopy $envAll.Values.control_plane.additional_files) }}
  {{- if $additional_files }}
      {{- $rke2cpfiles = tuple $envAll $additional_files | include "additional_files" | append $rke2cpfiles -}}
  {{- end }}
  {{- if $envAll.Values.audit_policies }}
      {{- $rke2cpfiles = include "audit_policy_config_file" $envAll | append $rke2cpfiles -}}
  {{- end }}
  {{- $rke2cpfiles = include "additional_ca" $envAll.Values | append $rke2cpfiles -}}
  {{- $rke2cpfiles = include "control_plane_resource_requests" $envAll.Values | append $rke2cpfiles -}}
  {{- if $rke2cpfiles -}}
  {{- range $rke2cpfiles }}
  {{ . | nindent 4 }}{{/* this line needs to have no leading spaces to ensure correct rendering */}}
  {{- end }}
  {{- else }}
      []
  {{- end }}
  registrationMethod: address
  registrationAddress: {{ $envAll.Values.cluster_virtual_ip }}
  postRKE2Commands:
    - set -e
    - timeout 900 /opt/sylva/bin/manifests-install.sh
    {{- $kubectl_command := "/var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml" }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ tuple $control_plane_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 6 }}
    {{- end }}
    - {{ $kubectl_command }} label node $(hostname) {{ index $osdetail "node-labels" }}
  {{- if $cp_additional_commands.post_bootstrap_commands }}
  additional_postRKE2Commands:
    {{ $cp_additional_commands.post_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  {{ include "control-plane-rollout-strategy" $envAll | indent 2 }}

{{- end }}

{{/* Convert dict `key: value` to list `key=value` and move additional commands to the end of command lists */}}
{{- define "cabpr-post-controlplane-resource" -}}
  {{- $_ := set .spec.agentConfig.kubelet "extraArgs" (. | dig "spec" "agentConfig" "kubelet" "extraArgs" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.agentConfig "nodeLabels" (. | dig "spec" "agentConfig" "nodeLabels" dict | include "transform_dict_to_list" | fromYamlArray) -}}
  {{- $_ := set .spec.agentConfig "nodeTaints" (. | dig "spec" "agentConfig" "nodeTaints" dict | include "transform_dict_to_list" | fromYamlArray) -}}

  {{- $_ := concat .spec.preRKE2Commands (.spec.additional_preRKE2Commands | default list) | set .spec "preRKE2Commands" -}}
  {{- $_ := unset .spec "additional_preRKE2Commands" -}}

  {{- $_ := concat .spec.postRKE2Commands (.spec.additional_postRKE2Commands | default list) | set .spec "postRKE2Commands" -}}
  {{- $_ := concat .spec.postRKE2Commands (list "/var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig annotate node $(hostname) post-commands-executed=true") | set .spec "postRKE2Commands" -}}
  {{- $_ := unset .spec "additional_postRKE2Commands" -}}
{{- end -}}
