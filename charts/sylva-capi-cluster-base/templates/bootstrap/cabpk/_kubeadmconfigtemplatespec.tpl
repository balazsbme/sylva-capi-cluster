{{- define "KubeadmConfig-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $machine_deployment_def := index . 1 -}}

  {{- $osdetail := include "get-os-details" (tuple $envAll (printf ".<infra>/.machine_deployment_default.<infra>/.machine_deployments.%s.<infra>" $machine_deployment_def.machinedeployment_name) $machine_deployment_def) | fromYaml -}}
  {{- $machine_kubelet_extra_args := $machine_deployment_def.kubelet_extra_args -}}
  {{- $machine_kubeadm := $machine_deployment_def.kubeadm -}}
  {{- $machine_additional_files := $machine_deployment_def.additional_files -}}
  {{- $machine_infra_provider := $machine_deployment_def.infra_provider -}}

  {{- $md_additional_commands := deepCopy ($envAll.Values.additional_commands | default dict) -}}
  {{- tuple $md_additional_commands $machine_deployment_def.additional_commands | include "merge-append" }}

spec:
  joinConfiguration:
    nodeRegistration:
      kubeletExtraArgs: {{ mergeOverwrite (deepCopy $envAll.Values.kubelet_extra_args) $machine_kubelet_extra_args | include "quote-dict-values" | nindent 8 }}
  {{- if $envAll.Values.ntp }}
  ntp: {{ $envAll.Values.ntp | toYaml | nindent 4 }}
  {{- end }}
  preKubeadmCommands:
    - set -e
    {{- include "kubeadm-alias-commands" (tuple "md") | nindent 4 }}
    {{- if and (eq $envAll.Values.cni.default_provider "cilium") (ne $envAll.Values.capi_providers.infra_provider "capd") }}
    - echo 'net.ipv4.conf.all.route_localnet = 1' | sudo tee /etc/sysctl.d/99-route-localnet.conf
    - sysctl -p /etc/sysctl.d/99-route-localnet.conf
    {{- end }}
    - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
    - | {{ include "kernel-inotify-limits" $envAll | nindent 6 }}
    - | {{ include "containerd-config.toml-registry-config" $envAll | nindent 6 }}
    - /opt/sylva/bin/sylva-update-ca.sh
    - | {{ include "host-entries" $envAll.Values | nindent 6 }}
  {{- if $md_additional_commands.pre_bootstrap_commands }}
  additional_preKubeadmCommands:
    {{ $md_additional_commands.pre_bootstrap_commands | toYaml | nindent 4 }}
  {{- end }}
  files:
  {{- $kubeadmctfiles := list -}}
  {{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") -}}
      {{-  $kubeadmctfiles = include "registry_mirrors" (tuple $envAll "") | append $kubeadmctfiles -}}
  {{- end }}
  {{- if $envAll.Values.proxies.http_proxy }}
      {{-  $kubeadmctfiles = include "containerd_proxy_conf" $envAll | append $kubeadmctfiles -}}
  {{- end }}
  {{- $additional_files := mergeOverwrite (deepCopy $envAll.Values.additional_files) $machine_additional_files }}
  {{- if $additional_files }}
      {{- $kubeadmctfiles = tuple $envAll $additional_files | include "additional_files" | append $kubeadmctfiles -}}
  {{- end }}
  {{- $kubeadmctfiles = include "additional_ca" $envAll.Values | append $kubeadmctfiles -}}
  {{- if $kubeadmctfiles }}
      {{- range $kubeadmctfiles -}}
          {{ . | nindent 4 }}
      {{- end }}
  {{- else }}
          []
  {{- end }}
  users: {{ mergeOverwrite (deepCopy ($envAll.Values.kubeadm | default dict)) $machine_kubeadm | dig "users" list | toYaml | nindent 10 }}
  postKubeadmCommands:
    - set -e
    {{- $kubectl_command := "kubectl --kubeconfig /etc/kubernetes/kubelet.conf" }}
    - {{ $kubectl_command }} label node $(hostname) {{ index $osdetail "node-labels" }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ tuple $machine_deployment_def $kubectl_command | include "shell-longhorn-node-metadata" | nindent 6 }}
    {{- end }}
{{- end }}

{{- define "KubeadmConfigTemplate-resource-overlay" }}
spec:
  template: {{ include "KubeadmConfig-resource-overlay" . | nindent 4 }}
{{- end }}

{{/* Move additional commands to the end of command lists */}}
{{- define "cabpk-post-configtemplate-resource" -}}
  {{- $_ := concat .spec.template.spec.preKubeadmCommands (.spec.template.spec.additional_preKubeadmCommands | default list) | set .spec.template.spec "preKubeadmCommands"  -}}
  {{- $_ := unset .spec.template.spec "additional_preKubeadmCommands" -}}

  {{- $kubectl_command := "kubectl --kubeconfig /etc/kubernetes/kubelet.conf" }}
  {{- $_ := concat .spec.template.spec.postKubeadmCommands
                   (list (tuple $kubectl_command | include "post-commands-node-annotation"))
            | set .spec.template.spec "postKubeadmCommands" -}}

{{- end -}}
