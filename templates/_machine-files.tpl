{{/*
Create the registry hosts .toml file
*/}}
{{- define "registry_mirrors" -}}
{{- $registryMirrors := get .Values "registry_mirrors" | default dict -}}
{{- $defaultSettings := get $registryMirrors "default_settings" | default dict -}}
{{- range $registry, $mirrors := get $registryMirrors "hosts_config" | default dict }}

  {{- $registryUrl := printf "https://%s" $registry }}
  {{- $defaultMirror := $registryUrl }}

  {{- range $_, $config := $mirrors }}
    {{- if get $config "is_default_mirror" }}
        {{- if (ne $defaultMirror $registryUrl) }}
          {{- fail (printf "Error: More than one default mirror found for registry '%s'" $registry) }}
        {{- end }}
        {{- $defaultMirror = $config.mirror_url }}
    {{- end }}
  {{- end }}

- path: /etc/containerd/registry.d/{{ $registry }}/hosts.toml
  owner: root
  permissions: "0644"
  content: |
    server = "{{ $defaultMirror }}"
    {{- range $_, $config := $mirrors }}
    [host."{{ $config.mirror_url }}"]
    {{- range $setting,$value := mergeOverwrite (deepCopy $defaultSettings) (get $config "registry_settings" | default dict) }}
      {{ $setting }} = {{ $value | toJson }}
{{- end }}
{{- end }}
{{- end }}
{{ end }}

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
  content: |
{{ .Files.Get "files/rke2.config.toml" | b64enc | indent 4 }}
{{- end }}

{{/*
Create the Kubernetes manifest for kubeadm VIP .yaml file
*/}}
{{- define "kubernetes_kubeadm_vip" -}}
- path: /etc/kubernetes/manifests/kube-vip.yaml
  owner: root:root
  permissions: "0644"
  content: |
    apiVersion: v1
    kind: Pod
    metadata:
      creationTimestamp: null
      name: kube-vip
      namespace: kube-system
    spec:
      containers:
      - args:
        - manager
        env:
        - name: svc_enable
          value: "true"
        - name: svc_election
          value: "false"
        - name: svc_leasename
          value: "plndr-cp-lock"
        - name: vip_leasename
          value: "plndr-cp-lock"
        - name: vip_arp
          value: "true"
        - name: port
          value: "6443"
        - name: vip_cidr
          value: "32"
        - name: cp_enable
          value: "true"
        - name: cp_namespace
          value: kube-system
        - name: vip_ddns
          value: "false"
        - name: vip_leaderelection
          value: "true"
        - name: vip_leaseduration
          value: "5"
        - name: vip_renewdeadline
          value: "3"
        - name: vip_retryperiod
          value: "1"
        - name: address
          value: {{ .Values.cluster_virtual_ip }}
        {{- if .Values.kube_vip.bgp_lbs }}
        - name: bgp_enable
          value: "true"
        {{- range $key, $value := .Values.kube_vip.bgp_lbs }}
        - name: {{ $key }}
          value: {{ $value }}
        {{- end }}
        {{- end }}
        - name: prometheus_server
          value: :2112
        # Renovate Bot needs additional information to detect the kube-vip version:
        # renovate: registryUrl=https://ghcr.io image=kube-vip/kube-vip
        image: {{ .Values.images.kube_vip.repository }}:{{ .Values.images.kube_vip.tag }}
        imagePullPolicy: Always
        name: kube-vip
        resources: {}
        securityContext:
          capabilities:
            add:
            - NET_ADMIN
            - NET_RAW
        volumeMounts:
        - mountPath: /etc/kubernetes/admin.conf
          name: kubeconfig
        - mountPath: /etc/hosts
          name: etchosts
      hostNetwork: true
      volumes:
      - hostPath:
          path: {{ (include "k8s-version-match" (tuple ">=1.29.0" .Values.k8s_version) | eq "true") | ternary "/etc/kubernetes/kube-vip.admin.conf" "/etc/kubernetes/admin.conf" }}
        name: kubeconfig
      - hostPath:
          path: /etc/kube-vip.hosts
        name: etchosts
- path: /etc/kube-vip.hosts
  owner: "root:root"
  permissions: "0644"
  content: 127.0.0.1 localhost kubernetes
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 MetalLB .yaml file
*/}}
{{- define "kubernetes_rke2_metallb" -}}
- path: /opt/rke2/sylva-manifests/metallb.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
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
        {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.metallb)  }}
        repoCA: |- {{ empty .Values.helm_extra_ca_certs.metallb | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.metallb | nindent 10 }}
        {{- end }}
        valuesContent: |- {{ .Values.metallb_helm_values | toYaml | nindent 10 }}

- path: /opt/rke2/sylva-manifests/metallb-resources.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
      ---
      apiVersion: helm.cattle.io/v1
      kind: HelmChart
      metadata:
        name: metallb-resources
        namespace: metallb-system
      spec:
        chart: {{ index .Values.helm_oci_url "metallb-resources" | default "metallb-resources" }}
        repo: {{ empty (index .Values.helm_oci_url "metallb-resources") | ternary "https://gitlab.com/api/v4/projects/62761003/packages/helm/base" "" }}
        version: {{ index .Values.helm_versions "metallb-resources" }}
        targetNamespace: metallb-system
        {{ if (or .Values.helm_extra_ca_certs.default (index .Values.helm_extra_ca_certs "metallb-resources")) }}
        repoCA: |- {{ empty (index .Values.helm_extra_ca_certs "metallb-resources") | ternary .Values.helm_extra_ca_certs.default (index .Values.helm_extra_ca_certs "metallb-resources") | nindent 10 }}
        {{ end }}
        valuesContent: |-
          {{ mergeOverwrite (dict "cluster_virtual_ip" .Values.cluster_virtual_ip) (deepCopy .Values.metallb) | toYaml | nindent 10 }}
{{- end -}}

{{/*
Create the Kubernetes manifest for RKE2 VIP .yaml file
*/}}
{{- define "kubernetes_rke2_vip" -}}
- path: /opt/rke2/sylva-manifests/cluster-vip.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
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
    ExecStart=/usr/local/bin/kube-api-vip-dnat.sh

    [Install]
    WantedBy=multi-user.target
{{- end }}

{{/*
Create a service file to enable access to API service
*/}}
{{- define "kubernetes_rke2_api_vip_rule" -}}
- path: /usr/local/bin/kube-api-vip-dnat.sh
  owner: "root:root"
  permissions: "0755"
  content: |
    #!/bin/bash

    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 6443 -m tcp -j DNAT --to-destination 127.0.0.1:6443
    iptables -t nat -I PREROUTING 1 -d {{ .Values.cluster_virtual_ip }}/32 -p tcp --dport 9345 -m tcp -j DNAT --to-destination 127.0.0.1:9345
{{- end }}

{{/*
Create the containerd proxy.conf file
*/}}
{{- define "containerd_proxy_conf" }}
- path: /etc/systemd/system/containerd.service.d/proxy.conf
  owner: root
  permissions: "0644"
  content: |
    [Service]
    Environment="HTTP_PROXY={{ .Values.proxies.http_proxy }}"
    Environment="HTTPS_PROXY={{ .Values.proxies.https_proxy }}"
    Environment="NO_PROXY={{ .Values.proxies.no_proxy }}"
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

{{/*
Create Calico helm charts
*/}}
{{- define "rke2_calico_helm_charts" }}
- path: /opt/rke2/sylva-manifests/rke2-calico-crd.yaml
  owner: root:root
  permissions: "0644"
  content: |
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
      {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico) }}
      repoCA: |- {{ empty .Values.helm_extra_ca_certs.calico | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico | nindent 10 }}
      {{- end }}
- path: /opt/rke2/sylva-manifests/rke2-calico.yaml
  owner: root:root
  permissions: "0644"
  content: |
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
      {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico) }}
      repoCA: |- {{ empty .Values.helm_extra_ca_certs.calico | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.calico | nindent 10 }}
      {{- end }}
{{- end }}

{{/*
Configure rke2-calico HelmChart to tolerate node.cloudprovider.kubernetes.io/uninitialized and node.kubernetes.io/not-ready,
enable wireguard, set mtu for capm3 clusters and configure the nodeAddressAutodetection
*/}}
{{- define "rke2_calico_helm_chart_config" }}
- path: /opt/rke2/sylva-manifests/rke2-calico-config.yaml
  owner: root:root
  permissions: "0644"
  content: |
    apiVersion: helm.cattle.io/v1
    kind: HelmChartConfig
    metadata:
      name: rke2-calico
      namespace: kube-system
    spec:
      valuesContent: |-
        {{ .Values.cni.calico.helm_values | toYaml | nindent 8 }}
{{- end }}

{{/*
Configure rke2-coredns HelmChart to tolerate node.cloudprovider.kubernetes.io/uninitialized
*/}}
{{- define "rke2_coredns_helm_chart_config" }}
- path: /var/lib/rancher/rke2/server/manifests/rke2-coredns-toleration.yaml
  owner: root:root
  permissions: "0644"
  content: |
    apiVersion: helm.cattle.io/v1
    kind: HelmChartConfig
    metadata:
      name: rke2-coredns
      namespace: kube-system
    spec:
      valuesContent: |-
        tolerations:
          - key: "node.cloudprovider.kubernetes.io/uninitialized"
            effect: "NoSchedule"
            value: "true"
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
Create the machine files defined from external files through chart values .additional_files
*/}}
{{- define "additional_files" -}}
{{- $envAll := index . 0 -}}
{{- $additional_files := index . 1 -}}
{{- range $file, $file_specs := $additional_files }}
- owner: {{ $file_specs.owner }}
  permissions: {{ $file_specs.permissions | quote }}
  {{- if $file_specs.path }}
  path: {{ $file_specs.path }}
  {{- else }}
  path: {{ $file }}
  {{- end }}
  {{- if $file_specs.content }}
    {{- if $file_specs.encoding }}
  encoding: {{ $file_specs.encoding }}
  content: |
{{ $file_specs.content | indent 4 }}
    {{- else }}
      {{/*********** protect $file_specs.content from unwanted evaluation
      Helm supports only Base64 & Base32 encoding, https://helm.sh/docs/chart_template_guide/function_list/#encoding-functions
      out of which CABPK & CABPR only support base64 */}}
  encoding: base64
  content: |
{{ $file_specs.content | b64enc | indent 4 }}
    {{- end }}
  {{- else if $file_specs.content_file }}
    {{- if not ($envAll.Files.Glob ($file_specs.content_file | clean)) }}
      {{- fail (printf "no such file exists: %s" $file_specs.content_file) -}}
    {{- end }}
    {{- if $file_specs.encoding }}
  encoding: {{ $file_specs.encoding }}
  content: |
{{ $envAll.Files.Get $file_specs.content_file | indent 4 }}
    {{- else }}
      {{/*********** protect $file_specs.content_file contents from unwanted evaluation
      Helm supports only Base64 & Base32 encoding, https://helm.sh/docs/chart_template_guide/function_list/#encoding-functions
      out of which CABPK & CABPR only support base64 */}}
  encoding: base64
  content: |
{{ $envAll.Files.Get $file_specs.content_file | b64enc | indent 4 }}
    {{- end }}
  {{- else if $file_specs.content_k8s_secret }}
  contentFrom:
    secret: {{ $file_specs.content_k8s_secret | toJson }}
  {{- end }}
{{- end }}
{{ end }}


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
- path: /opt/rke2/sylva-manifests/manifests-install.sh
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/bash

    # on installation of the _first_ node, we install MetalLB
    # (nodes that come up after the first one will have "server: https://<VIP>:9345" in /etc/rancher/rke2/config.yaml)
    kubectl="/var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml"
    if ! grep -q "^server: " /etc/rancher/rke2/config.yaml; then
        echo "Installing CNI"
        {{- if (eq .Values.cni.default_provider "calico") }}
        $kubectl apply -f /opt/rke2/sylva-manifests/rke2-calico-crd.yaml
        while ! $kubectl get -n kube-system job helm-install-rke2-calico-crd ; do sleep 5; done
        $kubectl -n kube-system wait job helm-install-rke2-calico-crd --for=condition=Complete --timeout=300s
        {{- end }}
        $kubectl apply -f /opt/rke2/sylva-manifests/rke2-{{ .Values.cni.default_provider}}-config.yaml
        $kubectl apply -f /opt/rke2/sylva-manifests/rke2-{{ .Values.cni.default_provider }}.yaml
        echo "Waiting for Calico to be ready..."
        while ! $kubectl get -n kube-system job helm-install-rke2-{{ .Values.cni.default_provider }} ; do sleep 5; done
        $kubectl -n kube-system wait job helm-install-rke2-{{ .Values.cni.default_provider }} --for=condition=Complete --timeout=600s
        echo "Installing Metallb"
        $kubectl apply -f /opt/rke2/sylva-manifests/metallb.yaml
        echo "Waiting for Metallb to be ready..."
        while ! $kubectl get -n metallb-system service metallb-webhook-service; do sleep 5; done
        $kubectl -n metallb-system wait deployment metallb-controller --for=jsonpath='{.status.readyReplicas}'=1 --timeout=300s
        echo "Create/update metallb resources to be controlled by Helm"
        $kubectl apply -f /opt/rke2/sylva-manifests/metallb-resources.yaml
        echo "Creating kubernetes-vip service"
        $kubectl apply -f /opt/rke2/sylva-manifests/cluster-vip.yaml
        echo "Waiting for the vip to be advertised"
        $kubectl -n kube-system wait svc cluster-vip --for=jsonpath='{.status.loadBalancer.ingress[0].ip}'='{{ .Values.cluster_virtual_ip }}'
        echo "Cleanup helm.cattle.io resources for metallb and calico"
        $kubectl -n metallb-system delete cm chart-content-metallb chart-content-metallb-resources
        $kubectl -n metallb-system delete secret chart-values-metallb chart-values-metallb-resources
        $kubectl -n metallb-system delete secret -l name=metallb,owner=helm
        $kubectl -n metallb-system delete secret -l name=metallb-resources,owner=helm
        $kubectl -n metallb-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' metallb metallb-resources
        $kubectl -n metallb-system delete helmchart metallb metallb-resources
        $kubectl -n kube-system delete cm chart-content-rke2-calico chart-content-rke2-calico-crd
        $kubectl -n kube-system delete secret chart-values-rke2-calico chart-values-rke2-calico-crd
        $kubectl -n kube-system delete secret -l 'name in (rke2-calico, rke2-calico-crd)',owner=helm
        $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-calico rke2-calico-crd
        $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-calico
        $kubectl annotate felixconfiguration default meta.helm.sh/release-name=rke2-calico
        $kubectl annotate felixconfiguration default  meta.helm.sh/release-namespace=kube-system
        $kubectl label  felixconfiguration default  app.kubernetes.io/managed-by=Helm
    fi
{{- end }}

{{/*
Create a script to configure reservedSystemCpus in the kubelet server configuration
*/}}

{{- define "kubelet-cpu-isol-update" }}
- path: /opt/rke2/sylva-manifests/kubelet-cpu-isol-update.sh
  owner: root:root
  permissions: "0755"
  content: |
    #!/bin/bash    
    kubelet_server_config_file="/var/lib/rancher/rke2/server/kubelet-configuration-file.yaml"
    # Wait for the files to be created 
    while [[ ! -f $kubelet_server_config_file || ! -f /var/lib/misc-sylva/cpus_config ]]; do
      sleep 20
    done
    kernel_cpus=$(grep kernel_cpus /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
    status=$(grep status /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
    if echo "$status" | grep -q "error" ; then
      echo "CPU isolation error "$status
      echo "Cloud init error"
      exit 1
    else
      if grep -q \"$kernel_cpus\" $kubelet_server_config_file; then
        echo "Kubelet CPU configuration already up to date"
      else
        if grep -q "^reservedSystemCPUs:" $kubelet_server_config_file; then
          sed -i "s/^reservedSystemCPUs:.*/reservedSystemCPUs: $kernel_cpus/" $kubelet_server_config_file
        else
          echo "reservedSystemCPUs: \"$kernel_cpus\"" >> $kubelet_server_config_file
        fi
      echo "Kubelet CPU configuration updated"
      fi
    fi 
    {{- end }}

{{/*
Create a Python script to for grub and reservedSystemCPUs
*/}}

{{- define "define_isolated_cpus" }}
- path: /opt/rke2/sylva-manifests/define_isolated_cpus.py
  owner: root:root
  permissions: "0755"
  content: |
    #!/usr/bin/python3
    """
        The aim of this python script is to gather CPU topology information for current
        system in order to compute the GRUB command line parameters required to isolate
        some cpus for kubernetes workload and allocate others to kernel, systemd and irq
    
        it takes several arguments:
        --reserved-system-cores  <int> [required]: the number of cores to dedicate to kernel, systemd and irq
        --output-file        <file-path> [required]: Yaml file create with CPU information and GRUB command line
    
        This script saves result into a file which will be later read by others processes
    """
    import subprocess
    from itertools import groupby
    from operator import itemgetter
    import yaml
    import json
    import argparse
    import logging
    import sys
    from pathlib import Path
    import os
    
    filename = __file__.split('/')[-1]
    
    logging.basicConfig(
        level=logging.INFO,
        format='%(levelname)s:'+filename+':%(message)s',
        stream=sys.stdout)
    
    
    class CpuTool:
        def __init__(self):
            self.discover_cpu_topology()
    
        def discover_cpu_topology(self):
            """
                discover cpu topology: cpu, core, numa, cpu model
                populates:
                self.topology : json result of `lscpu -e -J` command
                self.cores : dict of cores with theirs associated cpus and numa
                   example:
                        {
                            '0': { 'cpus': ['0','64'], 'numa': 0 },
                            '1': { 'cpus': ['1','65'], 'numa': 0 },
                            ....
                            '32': { 'cpus': ['32','96'], 'numa': 1 },
                            ....
                        }
            """
            cmd = ['sh', '-c', 'lscpu -e -J']
            output = subprocess.check_output(cmd)
            self.topology = json.loads(output.strip().decode('utf-8')).get('cpus')
            self.nb_numas = len(set([k['node'] for k in self.topology]))
            self.nb_cores = len(set([k['core'] for k in self.topology if k['node'] == '0']))
            self.nb_threads_per_core = len(
                set([k['cpu'] for k in self.topology if k['node'] == '0' and k['core'] == '0']))
            self.cores = {}
            for item in self.topology:
                if self.cores.get(item['core']):
                    self.cores[item['core']]['cpus'].append(item['cpu'])
                else:
                    self.cores[item['core']] = dict(cpus=[item['cpu']], numa=item['node'])
            cmd = ['sh', '-c', 'cat /proc/cpuinfo | grep -m 1 "model name" | cut -d":" -f 2 ']
            output = subprocess.check_output(cmd)
            self.cpu_model = output.strip().decode('utf-8')
    
        def get_allcpus_as_string(self):
            return ','.join([k['cpu'] for k in self.topology])
    
        def compute_related_siblings(self, core_num):
            """
                return cpus list corresponding to core_num from 1st core #0
                if multiple numas, cpus are spread over numas
            """
            cpus = []
            for numa_id in range(0, self.nb_numas):
                current_numa_cores = []
                for core in self.cores:
                    if self.cores[core]['numa'] == str(numa_id):
                        current_numa_cores.append(self.cores[core])
                for i in range(0, int(core_num / self.nb_numas)):
                    cpus += current_numa_cores[i]['cpus']
            return ",".join(cpus)
    
    
        def group_helper(self, unsorted_cores):
            ranges = []
            items = sorted([int(x) for x in unsorted_cores.split(',')])
            for _, group in groupby(enumerate(items), lambda index_item: index_item[0] - index_item[1]):
                group = list(map(itemgetter(1), group))
                if len(group) > 1:
                    ranges.append(f"{group[0]}-{group[-1]}")
                else:
                    ranges.append(f"%{group[0]}")
            return ','.join(ranges)
    
    
    def dump_result_in_file(result, file, status="ok"):
        with open(file, "w") as f:
            result['status'] = status
            f.write(
                yaml.safe_dump(result)
            )
    
    
    def log_error_and_stop(message, file, result={}):
        logging.error(message)
        result['status'] = f"error: {message}"
        dump_result_in_file(result, file)
        raise Exception(msg=msg)
    
    
    result = {}
    if __name__ == '__main__':
        parser = argparse.ArgumentParser(description='Compute cpu pinning for Sylva baremetal host')
        parser.add_argument('--reserved-system-cores',
                            dest='reserved_system_cores',
                            type=int,
                            required=True,
                            help="""
                                number of cores to dedicate for kernel, systemd and irq affinity
                                must be >= 1
                                """)
        parser.add_argument('--output-file',
                            dest='output_file',
                            type=str,
                            required=True,
                            help='file where result is saved as yaml')
        args = parser.parse_args()
        path = Path(args.output_file)
        if path.parent.exists():
            if path.exists() and path.is_file():
                logging.warning(f"{path} will be overwritten")
            if path.exists() and path.is_dir():
                msg = f"{path} must not be a directory"
                logging.error(msg)
                raise Exception(msg)
        else:
            try:
                os.makedirs(str(path.parent))
            except PermissionError:
                msg = f"Permission error to create {path.parent}"
                logging.error(msg)
                raise Exception(msg)
        try:
            output = subprocess.check_output(['lscpu', '--version'])
        except OSError:
            msg = "lscpu package is probably not installed on this machine (package util-linux)"
            log_error_and_stop(msg, args.output_file)
        tool = CpuTool()
        if args.reserved_system_cores < 1:
            msg = f"--reserved-system-cores {args.reserved_system_cores}"
            msg += " but must be >= 1"
            log_error_and_stop(msg, args.output_file)
        topology = dict(
            cpu_model=tool.cpu_model, nb_numa=tool.nb_numas, nb_cores=tool.nb_cores,
            threads_per_core=tool.nb_threads_per_core,
            total_threads=(tool.nb_numas*tool.nb_cores*tool.nb_threads_per_core))
        result = dict(topology=topology)
        logging.info(f"CPU topology: {topology}")
        all_cpus = tool.get_allcpus_as_string()
        logging.info(f"All vCPUs : {all_cpus}")
        if len(all_cpus.split(',')) >= (args.reserved_system_cores * tool.nb_threads_per_core):
            kernel_cpus = tool.compute_related_siblings(
               core_num=args.reserved_system_cores
            )
            result['kernel_cpus'] = kernel_cpus
            logging.info(f"Kernel cpus : {kernel_cpus}")
            remaining_intensive_cpus = set(all_cpus.split(",")) - set(kernel_cpus.split(","))
            if remaining_intensive_cpus:
                workload_cpus = tool.group_helper(','.join(remaining_intensive_cpus))
                result['workload_cpus'] = workload_cpus
                logging.info(f"Workload CPUs : {workload_cpus}")
                grub_cmd_line = f"nohz=on nohz_full={workload_cpus} "
                grouped_kernel_cpus = tool.group_helper(kernel_cpus)
                grub_cmd_line += f"systemd.cpu_affinity={grouped_kernel_cpus} "
                grub_cmd_line += f"irqaffinity={grouped_kernel_cpus}"
                logging.info(f"GRUB extra args : {grub_cmd_line}")
                result['cmdline'] = grub_cmd_line
                dump_result_in_file(result, args.output_file)
            else:
                msg = "All CPU are reserved for kernel, no more CPU available for workload !"
                log_error_and_stop(msg, args.output_file, result)
        else:
            msg = (f"Not enough CPUs on this baremetal host {len(all_cpus.split(','))} "
                   f"required: {args.reserved_system_cores}")
            log_error_and_stop(msg, args.output_file, result)
    {{- end -}}
