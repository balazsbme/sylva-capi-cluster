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
- path: /opt/sylva/rke2/manifests/metallb.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/metallb.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
      ---
      apiVersion: v1
      kind: Namespace
      metadata:
        name: metallb-system
        labels:
          pod-security.kubernetes.io/enforce: privileged
          pod-security.kubernetes.io/audit: privileged
          pod-security.kubernetes.io/warn: privileged
      ---
      apiVersion: helm.cattle.io/v1
      kind: HelmChart
      metadata:
        name: metallb
        namespace: metallb-system
      spec:
        bootstrap: true
        chart: {{ .Values.helm_oci_url.metallb | default "metallb" }}
        repo: {{ empty .Values.helm_oci_url.metallb | ternary "https://metallb.github.io/metallb" "" }}
        version: {{ .Values.helm_versions.metallb }}
        targetNamespace: metallb-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "metallb") | trim }}
{{- if $repoCA }}
      {{ $repoCA | nindent 8 }}
{{- end }}
        valuesContent: |- {{ .Values.metallb_helm_values | toYaml | nindent 10 }}
    {{- end }}

- path: /opt/sylva/rke2/manifests/metallb-resources.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/metallb-resources.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
      ---
      apiVersion: helm.cattle.io/v1
      kind: HelmChart
      metadata:
        name: metallb-resources
        namespace: metallb-system
      spec:
        bootstrap: true
        chart: {{ index .Values.helm_oci_url "metallb-resources" | default "metallb-resources" }}
        repo: {{ empty (index .Values.helm_oci_url "metallb-resources") | ternary "https://gitlab.com/api/v4/projects/62761003/packages/helm/base" "" }}
        version: {{ index .Values.helm_versions "metallb-resources" }}
        targetNamespace: metallb-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "metallb-resources") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 8 }}
{{- end }}
        valuesContent: |-
          {{ mergeOverwrite (dict "cluster_virtual_ip" .Values.cluster_virtual_ip) (deepCopy .Values.metallb) | toYaml | nindent 10 }}
    {{- end }}
{{- end -}}

{{/*
Create the Kubernetes manifest for RKE2 VIP .yaml file
*/}}
{{- define "kubernetes_rke2_vip" -}}
- path: /opt/sylva/rke2/manifests/cluster-vip.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/cluster-vip.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
      ---
      apiVersion: v1
      kind: Service
      metadata:
        name: cluster-vip
        namespace: kube-system
        annotations:
          metallb.io/allow-shared-ip: cluster-external-ip
          metallb.io/loadBalancerIPs: {{ .Values.cluster_virtual_ip }}
      spec:
        # metallb will only start handling the VIP once it has a corresponding service with endpoints
        # but we don't want that the API access (6443) relies on kube-proxy, because on agent nodes,
        # kube-proxy uses rke2-proxy that may fall-back to the VIP to access the API,
        # which could create a dead lock if endpoints are not up-to-date
        type: LoadBalancer
        loadBalancerClass: "sylva.org/metallb-class"
        ports:
        - name: rke2-proxy
          port: 54321
          protocol: TCP
          targetPort: 54321
        selector:
          component: kube-apiserver
    {{- end }}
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
- path: /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem
  owner: root:root
  permissions: "0644"
  content: |-
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else -}}
{{ .Values.helm_extra_ca_certs.default | nindent 6 }}
    {{ end -}}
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
- path: /opt/sylva/rke2/manifests/rke2-calico-crd.yaml
  owner: root:root
  permissions: "0644"
  content: |-
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-calico-crd.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 4 -}}
    {{- else }}
    apiVersion: helm.cattle.io/v1
    kind: HelmChart
    metadata:
      name: rke2-calico-crd
      namespace: kube-system
    spec:
      bootstrap: true
      chart: {{ index .Values.helm_oci_url "calico-crd" | default "rke2-calico-crd" }}
      repo: {{ empty (index .Values.helm_oci_url "calico-crd") | ternary "https://rke2-charts.rancher.io" "" }}
      version: {{ index .Values.helm_versions "calico-crd" }}
      targetNamespace: kube-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "calico") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 6 }}
{{- end -}}
    {{- end }}
- path: /opt/sylva/rke2/manifests/rke2-calico.yaml
  owner: root:root
  permissions: "0644"
  content: |-
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-calico.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 4 -}}
    {{- else }}
    apiVersion: helm.cattle.io/v1
    kind: HelmChart
    metadata:
      name: rke2-calico
      namespace: kube-system
    spec:
      bootstrap: true
      chart: {{ .Values.helm_oci_url.calico | default "rke2-calico" }}
      repo: {{ empty .Values.helm_oci_url.calico | ternary "https://rke2-charts.rancher.io" "" }}
      version: {{ .Values.helm_versions.calico }}
      targetNamespace: kube-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "calico") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 6 }}
{{- end -}}
    {{- end }}
{{- end }}

{{/*
Configure rke2-calico HelmChart to tolerate node.cloudprovider.kubernetes.io/uninitialized and node.kubernetes.io/not-ready,
enable wireguard, set mtu for capm3 clusters and configure the nodeAddressAutodetection
*/}}
{{- define "rke2_calico_helm_chart_config" }}
- path: /opt/sylva/rke2/manifests/rke2-calico-config.yaml
  owner: root:root
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-calico-config.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
      apiVersion: helm.cattle.io/v1
      kind: HelmChartConfig
      metadata:
        name: rke2-calico
        namespace: kube-system
      spec:
        valuesContent: |-
{{ .Values.cni.calico.helm_values | toYaml | nindent 10 }}
    {{- end }}
{{- end }}

{{/*
Create Cilium helm chart
*/}}
{{- define "rke2_cilium_helm_chart" }}
- path: /opt/sylva/rke2/manifests/rke2-cilium.yaml
  owner: root:root
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-cilium.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 6 -}}
    {{- else }}
    apiVersion: helm.cattle.io/v1
    kind: HelmChart
    metadata:
      name: rke2-cilium
      namespace: kube-system
    spec:
      bootstrap: true
      chart: {{ .Values.helm_oci_url.cilium | default "rke2-cilium" }}
      repo: {{ empty .Values.helm_oci_url.cilium | ternary "https://rke2-charts.rancher.io" "" }}
      version: {{ .Values.helm_versions.cilium }}
      targetNamespace: kube-system
      {{- include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "cilium") | nindent 6 }}
    {{- end }}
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
- path: /opt/sylva/rke2/manifests/rke2-coredns.yaml
  owner: root:root
  permissions: "0644"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/rke2/manifests/rke2-coredns.yaml")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 4 -}}
    {{- else }}
    apiVersion: helm.cattle.io/v1
    kind: HelmChart
    metadata:
      name: rke2-coredns
      namespace: kube-system
    spec:
      bootstrap: true
      chart: {{ index .Values.helm_oci_url "coredns" | default "rke2-coredns" }}
      repo: {{ empty (index .Values.helm_oci_url "coredns") | ternary "https://rke2-charts.rancher.io" "" }}
      version: {{ index .Values.helm_versions "coredns" }}
      targetNamespace: kube-system
{{- $repoCA := include "rke2_helm_repo_ca" (tuple .Values.helm_extra_ca_certs "coredns") | trim -}}
{{- if $repoCA }}
      {{ $repoCA | nindent 6 }}
{{- end }}
      valuesContent: |- {{ .Values.coredns.helm_values | toYaml | nindent 10 }}
    {{- end }}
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
- path: /opt/sylva/bin/manifests-install.sh
  owner: root:root
  permissions: "0755"
  content: |
    {{- $existingFile := trim (include "get-cp-file-content" (tuple . "/opt/sylva/bin/manifests-install.sh")) -}}
    {{- if (and .Values.freeze_first_node_files (not (empty $existingFile))) -}}
{{ $existingFile | nindent 4 -}}
    {{- else }}
    #!/bin/bash

    # on installation of the _first_ node, we install MetalLB
    # (nodes that come up after the first one will have "server: https://<VIP>:9345" in /etc/rancher/rke2/config.yaml)
    kubectl="/var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml"
    if ! grep -q "^server: " /etc/rancher/rke2/config.yaml; then
        {{ if .Values.helm_extra_ca_certs.default | default "" -}}
        if [ -f /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem ]; then
          echo "Defining rke2-helmchart-repo-ca ConfigMap"
          $kubectl create configmap -n kube-system --from-file=/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem rke2-helmchart-repo-ca
        fi
        {{- end }}
        echo "Installing CNI"
        default_cni={{ .Values.cni.default_provider }}
        if [ $default_cni == "calico" ] ; then
          $kubectl apply -f /opt/sylva/rke2/manifests/rke2-calico-crd.yaml
          while ! $kubectl get -n kube-system job helm-install-rke2-calico-crd ; do sleep 5; done
          $kubectl -n kube-system wait job helm-install-rke2-calico-crd --for=condition=Complete --timeout=300s
          $kubectl apply -f /opt/sylva/rke2/manifests/rke2-calico-config.yaml
          $kubectl apply -f /opt/sylva/rke2/manifests/rke2-calico.yaml
          echo "Waiting for Calico installation to start..."
          while ! $kubectl get -n kube-system job helm-install-rke2-calico ; do sleep 5; done
          echo "Waiting for Calico helmchart install to be ready..."
          $kubectl -n kube-system wait job helm-install-rke2-calico --for=condition=Complete --timeout=15m
        else
          $kubectl apply -f /opt/sylva/rke2/manifests/rke2-cilium-config.yaml
          $kubectl apply -f /opt/sylva/rke2/manifests/rke2-cilium.yaml
          echo "Waiting for Cilium installation to start..."
          while ! $kubectl get -n kube-system job helm-install-rke2-cilium ; do sleep 5; done
          echo "Waiting for Cilium helmchart install to be ready..."
          $kubectl -n kube-system wait job helm-install-rke2-cilium --for=condition=Complete --timeout=15m
          echo "Waiting for Cilium daemonset..."
          $kubectl -n kube-system wait daemonset cilium --for=jsonpath='{.status.numberReady}'=1 --timeout=10m
        fi
        $kubectl apply -f /opt/sylva/rke2/manifests/rke2-coredns.yaml
        echo "Waiting for Coredns to be ready..."
        while ! $kubectl get -n kube-system job helm-install-rke2-coredns; do sleep 5; done
        $kubectl -n kube-system wait job helm-install-rke2-coredns --for=condition=Complete --timeout=300s
        echo "Installing Metallb"
        {{ if .Values.helm_extra_ca_certs.default | default "" -}}
        if [ -f /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem ]; then
          $kubectl create namespace metallb-system
          $kubectl create configmap -n metallb-system --from-file=/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem rke2-helmchart-repo-ca
        fi
        {{- end }}
        $kubectl apply -f /opt/sylva/rke2/manifests/metallb.yaml
        echo "Waiting for Metallb to be ready..."
        while ! $kubectl get -n metallb-system service metallb-webhook-service; do sleep 5; done
        $kubectl -n metallb-system wait deployment metallb-controller --for=jsonpath='{.status.readyReplicas}'=1 --timeout=300s
        echo "Create/update metallb resources to be controlled by Helm"
        $kubectl apply -f /opt/sylva/rke2/manifests/metallb-resources.yaml
        echo "Creating kubernetes-vip service"
        $kubectl apply -f /opt/sylva/rke2/manifests/cluster-vip.yaml
        echo "Waiting for the vip to be advertised"
        $kubectl -n kube-system wait svc cluster-vip --for=jsonpath='{.status.loadBalancer.ingress[0].ip}'='{{ .Values.cluster_virtual_ip }}'
        echo "Cleanup helm.cattle.io resources for metallb and {{ .Values.cni.default_provider }}"
        $kubectl -n metallb-system delete cm chart-content-metallb chart-content-metallb-resources
        $kubectl -n metallb-system delete secret chart-values-metallb chart-values-metallb-resources
        $kubectl -n metallb-system delete secret -l name=metallb,owner=helm
        $kubectl -n metallb-system delete secret -l name=metallb-resources,owner=helm
        $kubectl -n metallb-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' metallb metallb-resources
        $kubectl -n metallb-system delete helmchart metallb metallb-resources
        {{- if (eq .Values.cni.default_provider "calico") }}
        $kubectl -n kube-system delete cm chart-content-rke2-calico chart-content-rke2-calico-crd
        $kubectl -n kube-system delete secret chart-values-rke2-calico chart-values-rke2-calico-crd
        $kubectl -n kube-system delete secret -l 'name in (rke2-calico, rke2-calico-crd)',owner=helm
        $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-calico rke2-calico-crd
        $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-calico rke2-calico-crd
        $kubectl annotate felixconfiguration default meta.helm.sh/release-name=rke2-calico
        $kubectl annotate felixconfiguration default  meta.helm.sh/release-namespace=kube-system
        $kubectl label  felixconfiguration default  app.kubernetes.io/managed-by=Helm
        {{- else if (eq .Values.cni.default_provider "cilium") }}
        $kubectl -n kube-system delete cm chart-content-rke2-cilium
        $kubectl -n kube-system delete secret chart-values-rke2-cilium
        $kubectl -n kube-system delete secret -l name=rke2-cilium,owner=helm
        $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-cilium
        $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-cilium
        {{- end }}
        $kubectl -n kube-system delete cm chart-content-rke2-coredns
        $kubectl -n kube-system delete secret chart-values-rke2-coredns
        $kubectl -n kube-system delete secret -l name=rke2-coredns,owner=helm
        $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-coredns
        $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-coredns
    fi
    {{- end }}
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
