{{- define "rke2-files" -}}
  {{- $envAll := index . 0 -}}
  {{- $type := index . 1 -}}
  {{- $reserved_system_cores := index . 2 -}}
{{- if ne ($reserved_system_cores | int) 0 }}
  {{/*
  Create a script to configure reservedSystemCpus in the kubelet server configuration
  */}}
- path: /opt/sylva/bin/kubelet-cpu-isol-update.sh
  owner: root:root
  permissions: "0755"
  content: |-{{ $envAll.Files.Get "files/kubelet-cpu-isol-update.sh" | nindent 4 }}
  {{/*
  Create a Python script to for grub and reservedSystemCPUs
  */}}
- path: /opt/sylva/bin/define-isolated-cpus.py
  owner: root:root
  permissions: "0755"
  content: |-{{ $envAll.Files.Get "files/define-isolated-cpus.py" | nindent 4 }}
{{- end }}
{{- if ($envAll.Values.registry_mirrors | dig "hosts_config" "") }}
{{ include "registry_mirrors" (tuple $envAll "") }}
{{- end }}
{{ include "additional_ca" $envAll.Values }}
  {{/*
  Create the RKE2 containerd config .toml file
  */}}
- path: /var/lib/rancher/rke2/agent/etc/containerd/config.toml.tmpl
  owner: "root:root"
  permissions: "0640"
  encoding: base64
  # Template copied from https://github.com/k3s-io/k3s/blob/master/pkg/agent/templates/templates_linux.go
  # adapted to use /etc/containerd/registry.d directory for registry configuration (to be consistent with kubeadm)
  content: {{ include "rke2-config-toml" . | b64enc }}
  {{- if $envAll.Values.proxies.http_proxy }}
  {{/*
  Create the RKE2-agent containerd proxy settings file
  */}}
- path: /etc/default/rke2-agent
  owner: root:root
  permissions: "0644"
  content: |
    HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
    HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
    NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
  {{- end }}
  {{- if eq $type "cp" -}}
    {{- if $envAll.Values.proxies.http_proxy }}
  {{/*
  Create the RKE2-server containerd proxy settings file
  */}}
- path: /etc/default/rke2-server
  owner: root:root
  permissions: "0644"
  content: |
    HTTP_PROXY={{ $envAll.Values.proxies.http_proxy }}
    HTTPS_PROXY={{ $envAll.Values.proxies.https_proxy }}
    NO_PROXY={{ $envAll.Values.proxies.no_proxy }}
    {{- end }}
  {{/* Definition for manifest file for rke2-helmchart-repo-ca.pem file */}}
    {{- if $envAll.Values.helm_extra_ca_certs.default | default "" }}
- path: /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: helm-extra-ca-certs
    {{- end }}
    {{- if ne $envAll.Values.capi_providers.infra_provider "capd" }}
  {{/*
  Create the Kubernetes manifest for RKE2 MetalLB .yaml file
  */}}
- path: /opt/sylva/rke2/manifests/metallb.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: metallb
- path: /opt/sylva/rke2/manifests/metallb-resources.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    secret:
      name: rke2-files
      key: metallb-resources
  {{/*
  Create the Kubernetes manifest for RKE2 VIP .yaml file
  */}}
- path: /opt/sylva/rke2/manifests/cluster-vip.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: cluster-vip
  {{/*
  Create a service file to enable access to API service
  */}}
- path: /etc/systemd/system/kube-api-vip-dnat.service
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: api-vip-service
  {{/*
  Create iptables rules to redirect access to API service
  */}}
- path: /opt/sylva/bin/kube-api-vip-dnat.sh
  owner: "root:root"
  permissions: "0755"
  contentFrom:
    configMap:
      name: rke2-files
      key: api-vip-dnat
  {{/*
  Create Calico helm charts
  */}} 
    {{- if (eq $envAll.Values.cni.default_provider "calico") }}
- path: /opt/sylva/rke2/manifests/rke2-calico-crd.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-calico-crd
- path: /opt/sylva/rke2/manifests/rke2-calico.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-calico
- path: /opt/sylva/rke2/manifests/rke2-calico-config.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-calico-config
    {{- end -}}
  {{/*
  Create Cilium helm charts
  */}}
    {{- if (eq $envAll.Values.cni.default_provider "cilium") }}
- path: /opt/sylva/rke2/manifests/rke2-cilium.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-cilium
- path: /opt/sylva/rke2/manifests/rke2-cilium-config.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-cilium-config
    {{- end -}}
  {{/*
  Create coredns helm chart
  */}}
- path: /opt/sylva/rke2/manifests/rke2-coredns.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    configMap:
      name: rke2-files
      key: rke2-coredns
    {{- end }}
  {{/*
  Create the kubernetes audit policy file defined from  policy rules defines in user values
  */}}
    {{- if $envAll.Values.audit_policies -}}
- path: /etc/rancher/rke2/audit-policy.yaml
  owner: root:root
  permissions: "0400"
  contentFrom:
    configMap:
      name: rke2-files
      key: audit-policies
    {{- end -}}
  {{/*
  Create a script to install the CNI manifests and Metallb
  */}}
- path: /opt/sylva/bin/manifests-install.sh
  owner: "root:root"
  permissions: "0755"
  contentFrom:
    configMap:
      name: rke2-files
      key: sylva-manifests-install
  {{- end }}
{{- end -}}

{{/* produce either repoCA or repoCAConfigMap for a given chart

input:
* .Values.helm_extra_ca_certs
* key under this dict (referring to a chart to install)

will produce either repoCA with the cert for this chart
or repoCAConfigMap pointing to the rke2-helmchart-repo-ca containing the default cert
or nothing if the later is not defined

example: {{- include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "calico") }}

  will return:
  * either repoCA == .Values.helm_extra_ca_certs.calico, if it's defined and different from .Values.helm_extra_ca_certs.default
  * or, if .Values.helm_extra_ca_certs.default is defined, repoCAConfigMap pointing to rke2-helmchart-repo-ca ConfigMap (containing .Values.helm_extra_ca_certs.default)
  * or else nothing

*/}}
{{- define "rke2_helm_repo_ca" -}}
  {{- $ca_certs := index . 0 -}}
  {{- $item := index . 1 -}}

  {{- if and (get $ca_certs $item) (not (eq $ca_certs.default (get $ca_certs $item))) }}
repoCA: |- {{ (get $ca_certs $item) | nindent 2 -}}
  {{- else if $ca_certs.default }}
repoCAConfigMap:
  name: rke2-helmchart-repo-ca
  {{- end }}
{{- end -}}

{{/*
Configure rke2-kubelet-config-file
*/}}
{{- define "rke2-kubelet-config-file" }}
- path: /var/lib/rancher/rke2/server/kubelet-configuration-file.yaml
  owner: root:root
  permissions: "0644"
  content: |
    ---
    apiVersion: kubelet.config.k8s.io/v1beta1
    kind: KubeletConfiguration
    {{ if . }}
    {{ . | toYaml | nindent 4 }}
    {{ end }}
{{- end }}

{{/*
Create the kubernetes audit policy file defined from  policy rules defines in user values
*/}}
{{- define "audit_policy_config_file" -}}
{{ if .Values.audit_policies }}
- path: /etc/rancher/rke2/audit-policy.yaml
  owner: root:root
  permissions: "0400"
  content: |
    apiVersion: audit.k8s.io/v1
    kind: Policy
    {{ if .Values.audit_policies.omitStages }}
    omitStages: {{ .Values.audit_policies.omitStages | toYaml | nindent 4 }}
    {{- end }}
    rules:
    {{ .Values.audit_policies.rules | toYaml | trim | nindent 4 }}
{{- end }}
{{- end }}

