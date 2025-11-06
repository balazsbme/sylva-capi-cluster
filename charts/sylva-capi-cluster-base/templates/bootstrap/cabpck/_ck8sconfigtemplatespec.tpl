{{- define "CK8sConfig-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $machine_ck8s := $machine_deployment_def.ck8s -}}
  {{- $machine_additional_files := $machine_deployment_def.additional_files -}}
  {{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

  {{- $node_class_additional_commands := deepCopy (tuple $envAll "additional_commands" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}
  {{- $node_class_nodeAnnotations := deepCopy (tuple $envAll "nodeAnnotations" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml) }}

  {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- tuple $md_additional_commands $machine_deployment_def.additional_commands $node_class_additional_commands | include "merge-append" -}}

  {{- $kubeletExtraArgs := list -}}
  {{- $kubeletExtraArgs = mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) (deepCopy $machine_deployment_def.kubelet_extra_args) (deepCopy (tuple $envAll "kubelet_extra_args" $machine_deployment_def.node_class | include "get_node_class_argument" | fromYaml)) -}}

spec:
  localPath: /capi/snap-binaries
  airGapped: {{ $envAll.Values.air_gapped }}
  additionalUserData:
    users: | {{ mergeOverwrite (deepCopy ($envAll.Values.ck8s | default dict)) $machine_ck8s | dig "users" list | toYaml | nindent 6 }}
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
        {{- if (or (include "k8s-version-match" (tuple ">=1.32.0" $envAll.Values.k8s_version)) (ne $key "eviction-hard")) }}
          {{- $keyVal := printf "--%s: '%s'" ($key | toString) ($value | toString) }}
          {{- $keyVal | nindent 4 }}
        {{- end }}
      {{- end }}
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
  - | {{ tuple $envAll $machine_deployment_def.node_class | include "get_node_class_grub_command" | nindent 4 }}
  - | {{ include "kernel-inotify-limits" $envAll | nindent 4 }}
  {{- if $envAll.Values.enable_longhorn }}
  - | {{ include "shell-longhorn-mounts" $envAll | nindent 4 }}
  {{- end }}
  {{- if $md_additional_commands.pre_bootstrap_commands }}
    {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 2 }}
  {{- end }}

  postRunCommands:
  {{- $kubectl_command := "/snap/k8s/current/bin/kubectl --kubeconfig /etc/kubernetes/kubelet.conf" }}
  - | {{ tuple $kubectl_command | include "check-node-exists" | nindent 4 }}
  {{- if $envAll.Values.enable_longhorn }}
  - | {{ tuple $machine_deployment_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 4 }}
  {{- end }}
  {{- if $md_additional_commands.post_bootstrap_commands }}
    {{ $md_additional_commands.post_bootstrap_commands | toYaml | nindent 2 }}
  {{- end }}

  nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}

{{- end }}

{{- define "CK8sConfigTemplate-resource-overlay" }}
spec:
  template: {{ include "CK8sConfig-resource-overlay" . | nindent 4 }}
{{- end }}
