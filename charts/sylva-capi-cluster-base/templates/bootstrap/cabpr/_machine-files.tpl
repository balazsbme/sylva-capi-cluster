{{/*
Create the RKE2 containerd config .toml file
*/}}
{{- define "rke2_config_toml" -}}
- path: /var/lib/rancher/rke2/agent/etc/containerd/config.toml.tmpl
  owner: "root:root"
  permissions: "0640"
  encoding: base64
  # Template copied from https://github.com/k3s-io/k3s/blob/master/pkg/agent/templates/templates_linux.go
  # adapted to use /etc/containerd/registry.d directory for registry configuration (to be consistent with kubeadm)
  content: {{ include "rke2-config-toml" . | b64enc }}
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 MetalLB .yaml file
*/}}
{{- define "kubernetes_rke2_metallb" -}}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/metallb.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "metallb.yaml.tpl"
                                ) | nindent 2 }}
- path: /opt/sylva/rke2/manifests/metallb-resources.yaml
  owner: "root:root"
  permissions: "0644"
  contentFrom:
    secret:
      name: rke2-cp-files
      key: metallb-resources
{{- end -}}

{{/*
Create the Kubernetes manifest for RKE2 VIP .yaml file
*/}}
{{- define "kubernetes_rke2_vip" -}}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/cluster-vip.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "cluster-vip.yaml.tpl"
                                ) | nindent 2 }}
{{- end -}}

{{/*
Create a service file to enable access to API service
*/}}
{{- define "kubernetes_rke2_api_vip_svc" -}}
- path: /etc/systemd/system/kube-api-vip-dnat.service
  owner: "root:root"
  permissions: "0644"
  content: |
    [Unit]
    Description=Enable access to k8S and rke2 APIs via cluster VIP
    After=network.target

    [Service]
    ExecStart=/opt/sylva/bin/kube-api-vip-dnat.sh

    [Install]
    WantedBy=multi-user.target
{{- end }}

{{/*
Create a service file to enable access to API service
*/}}
{{- define "kubernetes_rke2_api_vip_rule" -}}
- path: /opt/sylva/bin/kube-api-vip-dnat.sh
  owner: "root:root"
  permissions: "0755"
  content: |
    #!/bin/bash

    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 6443 -m tcp -j DNAT --to-destination 127.0.0.1:6443
    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 9345 -m tcp -j DNAT --to-destination 127.0.0.1:9345
{{- end }}

{{/*
Create the RKE2-server containerd proxy settings file
*/}}
{{- define "rke2_server_containerd_proxy" }}
- path: /etc/default/rke2-server
  owner: root:root
  permissions: "0644"
  content: |
    HTTP_PROXY={{ .Values.proxies.http_proxy }}
    HTTPS_PROXY={{ .Values.proxies.https_proxy }}
    NO_PROXY={{ .Values.proxies.no_proxy }}
{{- end }}

{{/*
Create the RKE2-agent containerd proxy settings file
*/}}
{{- define "rke2_agent_containerd_proxy" }}
- path: /etc/default/rke2-agent
  owner: root:root
  permissions: "0644"
  content: |
    HTTP_PROXY={{ .Values.proxies.http_proxy }}
    HTTPS_PROXY={{ .Values.proxies.https_proxy }}
    NO_PROXY={{ .Values.proxies.no_proxy }}
{{- end }}

{{/* Definition for manifest file for rke2-helmchart-repo-ca.pem file */}}
{{- define "rke2_helm_repo_ca_pem_file" -}}
  {{- if .Values.helm_extra_ca_certs.default | default "" }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "helm-extra-ca-certs.yaml.tpl"
                                ) | nindent 2 }}
  {{ end -}}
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
Create Calico helm charts
*/}}
{{- define "rke2_calico_helm_charts" }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-calico-crd.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-calico-crd.yaml.tpl"
                                ) | nindent 2 }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-calico.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-calico.yaml.tpl"
                                ) | nindent 2 }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-calico-config.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-calico-config.yaml.tpl"
                                ) | nindent 2 }}
{{- end }}

{{/*
Create Cilium helm chart
*/}}
{{- define "rke2_cilium_helm_chart" }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-cilium.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-cilium.yaml.tpl"
                                ) | nindent 2 }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-cilium-config.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-cilium-config.yaml.tpl"
                                ) | nindent 2 }}
{{- end }}

{{/*
Configure rke2-cilium HelmChart
*/}}
{{- define "rke2_cilium_helm_chart_config" }}
- path: /opt/sylva/rke2/manifests/rke2-cilium-config.yaml
  owner: root:root
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-cilium-config.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
    apiVersion: helm.cattle.io/v1
    kind: HelmChartConfig
    metadata:
      name: rke2-cilium
      namespace: kube-system
    spec:
      valuesContent: |-
        {{ .Values.cni.cilium.helm_values | toYaml | nindent 8 }}
    {{- end }}
{{- end }}

{{/*
Create coredns helm chart
*/}}
{{- define "rke2_coredns_helm_chart" }}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/rke2/manifests/rke2-coredns.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "rke2-coredns.yaml.tpl"
                                ) | nindent 2 }}
{{- end }}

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

{{/*
Create a script to install the CNI manifests and Metallb
*/}}
{{- define "sylva-manifests-install" -}}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/opt/sylva/bin/manifests-install.sh"
                                              "owner" "root:root"
                                              "permissions" "0755")
                                       "sylva-manifests-install.sh.tpl"
                                ) | nindent 2 }}
{{- end }}

{{/*
Create a script to configure reservedSystemCpus in the kubelet server configuration
*/}}

{{- define "kubelet-cpu-isol-update" }}
- path: /opt/sylva/bin/kubelet-cpu-isol-update.sh
  owner: root:root
  permissions: "0755"
  content: |-{{ .Files.Get "files/kubelet-cpu-isol-update.sh" | nindent 4 }}
{{- end }}

{{/*
Create a Python script to for grub and reservedSystemCPUs
*/}}

{{- define "define_isolated_cpus" }}
- path: /opt/sylva/bin/define-isolated-cpus.py
  owner: root:root
  permissions: "0755"
  content: |-{{ .Files.Get "files/define-isolated-cpus.py" | nindent 4 }}
{{- end -}}
