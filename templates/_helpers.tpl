{{/*
Expand the name of the chart.
*/}}
{{- define "sylva-capi-cluster.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "sylva-capi-cluster.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "sylva-capi-cluster.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "sylva-capi-cluster.labels" -}}
helm.sh/chart: {{ include "sylva-capi-cluster.chart" . }}
{{ include "sylva-capi-cluster.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "sylva-capi-cluster.selectorLabels" -}}
app.kubernetes.io/name: {{ include "sylva-capi-cluster.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "sylva-capi-cluster.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "sylva-capi-cluster.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the registry hosts .toml file
*/}}
{{- define "registry_mirrors" -}}
{{- $registryMirrors := get .Values "registry_mirrors" | default dict -}}
{{- $defaultSettings := get $registryMirrors "default_settings" | default dict -}}
{{- range $registry, $mirrors := get $registryMirrors "hosts_config" | default dict }}
- path: /etc/containerd/registry.d/{{ $registry }}/hosts.toml
  owner: root
  permissions: "0644"
  content: |
    server = "https://{{ $registry }}"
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
  permissions: "064O"
  encoding: base64
  # Template copied from https://github.com/k3s-io/k3s/blob/master/pkg/agent/templates/templates_linux.go
  # adapted to use /etc/containerd/registry.d directory for registry configuration (to be consistent with kubeadm)
  # it is base64-encoded otherwise it causes errors in flux substitution (see https://github.com/fluxcd/flux2/issues/3520)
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
          value: {{ .Values.cluster_external_ip }}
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
      hostAliases:
      - hostnames:
        - kubernetes
        ip: 127.0.0.1
      hostNetwork: true
      volumes:
      - hostPath:
          path: /etc/kubernetes/admin.conf
        name: kubeconfig
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 ingress .yaml file
*/}}
{{- define "kubernetes_rke2_ingress" -}}
- path: /var/lib/rancher/rke2/server/manifests/ingress.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
      ---
      apiVersion: helm.cattle.io/v1
      kind: HelmChartConfig
      metadata:
        name: rke2-ingress-nginx
        namespace: kube-system
      spec:
        valuesContent: |-
          controller:
            publishService:
              enabled: true
            hostNetwork: false
            service:
              enabled: true
              loadBalancerIP: "{{ .Values.cluster_external_ip }}"
              annotations:
                metallb.universe.tf/allow-shared-ip: "{{ .Values.cluster_external_ip }}"
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 MetalLB .yaml file
*/}}
{{- define "kubernetes_rke2_metallb" -}}
- path: /var/lib/rancher/rke2/server/manifests/metallb.yaml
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
        chart: {{ .Values.metallb_helm_oci_url | default "metallb" }}
        repo: {{ empty .Values.metallb_helm_oci_url | ternary "https://metallb.github.io/metallb" "" }}
        version: {{ .Values.metallb_helm_version }}
        targetNamespace: metallb-system
        valuesContent: |-
          controller:
            nodeSelector:
              node-role.kubernetes.io/control-plane: "true"
            tolerations:
            - key: node.cloudprovider.kubernetes.io/uninitialized
              value: "true"
              effect: NoSchedule
            - effect: NoExecute
              key: node-role.kubernetes.io/etcd
            - effect: NoSchedule
              key: node-role.kubernetes.io/master
            - effect: NoSchedule
              key: node-role.kubernetes.io/control-plane
          speaker:
            nodeSelector:
              node-role.kubernetes.io/control-plane: "true"
            tolerations:
            - key: node.cloudprovider.kubernetes.io/uninitialized
              value: "true"
              effect: NoSchedule
            - effect: NoExecute
              key: node-role.kubernetes.io/etcd
            - effect: NoSchedule
              key: node-role.kubernetes.io/master
            - effect: NoSchedule
              key: node-role.kubernetes.io/control-plane
      ---
      apiVersion: metallb.io/v1beta1
      kind: IPAddressPool
      metadata:
        name: lbpool
        namespace: metallb-system
      spec:
        addresses:
          - {{ .Values.cluster_external_ip }}/32
      ---
      apiVersion: metallb.io/v1beta1
      kind: L2Advertisement
      metadata:
        name: l2advertisement
        namespace: metallb-system
      spec:
        ipAddressPools:
        - lbpool
{{- if eq .Values.capi_providers.infra_provider "capm3" }}
        # TODO: inject physical interface from control plane node values
        interfaces:
        - bond0
{{- end }}
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 VIP .yaml file
*/}}
{{- define "kubernetes_rke2_vip" -}}
- path: /var/lib/rancher/rke2/server/manifests/kubernetes-vip.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
      ---
      apiVersion: v1
      kind: Service
      metadata:
        name: kubernetes-vip
        namespace: kube-system
        annotations:
          metallb.universe.tf/allow-shared-ip: "{{ .Values.cluster_external_ip }}"
      spec:
        type: LoadBalancer
        loadBalancerIP: {{ .Values.cluster_external_ip }}
        ports:
        - name: https
          port: 6443
          protocol: TCP
          targetPort: 6443
        - name: rancher
          port: 9345
          protocol: TCP
          targetPort: 9345
        selector:
          component: kube-apiserver
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 CIS profile cert-manager pod security policy .yaml file
*/}}
{{- define "kubernetes_rke2_cert_manager_psp" -}}
- path: /var/lib/rancher/rke2/server/manifests/cert-manager-psp.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    ---
    apiVersion: policy/v1beta1
    kind: PodSecurityPolicy
    metadata:
      annotations:
        meta.helm.sh/release-name: cert-manager
        meta.helm.sh/release-namespace: cert-manager
        seccomp.security.alpha.kubernetes.io/allowedProfileNames: '*'
      labels:
        app.kubernetes.io/managed-by: Helm
      name: cert-manager
    spec:
      privileged: false
      allowPrivilegeEscalation: false
      allowedCapabilities: []  # default set of capabilities are implicitly allowed
      volumes:
      - 'configMap'
      - 'emptyDir'
      - 'projected'
      - 'secret'
      - 'downwardAPI'
      hostNetwork: false
      hostIPC: false
      hostPID: false
      runAsUser:
        rule: 'MustRunAs'
        ranges:
        - min: 1000
          max: 1000
      seLinux:
        rule: 'RunAsAny'
      supplementalGroups:
        rule: 'MustRunAs'
        ranges:
        - min: 1000
          max: 1000
      fsGroup:
        rule: 'MustRunAs'
        ranges:
        - min: 1000
          max: 1000
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 CIS profile MetalLB pod security policy, role and role binding .yaml file
*/}}
{{- define "kubernetes_rke2_metallb_psp" -}}
- path: /var/lib/rancher/rke2/server/manifests/metallb-psp.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    ---
    apiVersion: policy/v1beta1
    kind: PodSecurityPolicy
    metadata:
      labels:
        app.kubernetes.io/instance: metallb
        app.kubernetes.io/name: metallb
      name: metallb-speaker
    spec:
      allowPrivilegeEscalation: false
      allowedCapabilities:
      - NET_ADMIN
      - NET_RAW
      allowedHostPaths: []
      defaultAddCapabilities: []
      defaultAllowPrivilegeEscalation: false
      fsGroup:
        rule: RunAsAny
      hostIPC: false
      hostNetwork: true
      hostPID: false
      hostPorts:
      - max: 7472
        min: 7472
      - max: 7946
        min: 7946
      privileged: true
      readOnlyRootFilesystem: true
      requiredDropCapabilities:
      - ALL
      runAsUser:
        rule: RunAsAny
      seLinux:
        rule: RunAsAny
      supplementalGroups:
        rule: RunAsAny
      volumes:
      - configMap
      - downwardAPI
      - projected
      - secret
      - emptyDir
    ---
    apiVersion: rbac.authorization.k8s.io/v1
    kind: Role
    metadata:
      name: metallb-speaker-role
      namespace: metallb-system
    rules:
    - apiGroups:
      - policy
      resourceNames:
      - metallb-speaker
      resources:
      - podsecuritypolicies
      verbs:
      - use
    ---
    apiVersion: rbac.authorization.k8s.io/v1
    kind: RoleBinding
    metadata:
      name: metallb-speaker-rb
      namespace: metallb-system
    roleRef:
      apiGroup: rbac.authorization.k8s.io
      kind: Role
      name: metallb-speaker-role
    subjects:
    - kind: ServiceAccount
      name: metallb-speaker
{{- end }}

{{/*
Create the Kubernetes manifest for RKE2 CIS profile tigera pod security policy .yaml file
*/}}
{{- define "kubernetes_rke2_tigera_psp" -}}
- path: /var/lib/rancher/rke2/server/manifests/tigera-psp.yaml
  owner: "root:root"
  permissions: "0644"
  content: |
    ---
    apiVersion: policy/v1beta1
    kind: PodSecurityPolicy
    metadata:
      annotations:
        meta.helm.sh/release-name: rke2-calico
        meta.helm.sh/release-namespace: kube-system
        seccomp.security.alpha.kubernetes.io/allowedProfileNames: '*'
      labels:
        app.kubernetes.io/managed-by: Helm
      name: tigera-operator
    spec:
      allowPrivilegeEscalation: false
      fsGroup:
        ranges:
        - max: 65535
          min: 1
        rule: MustRunAs
      hostNetwork: true
      hostPorts:
      - max: 65535
        min: 0
      requiredDropCapabilities:
      - ALL
      runAsUser:
        rule: MustRunAsNonRoot
      seLinux:
        rule: RunAsAny
      supplementalGroups:
        ranges:
        - max: 65535
          min: 1
        rule: MustRunAs
      volumes:
      - hostPath
      - configMap
      - emptyDi
      - projected
      - secret
      - downwardAPI
      - persistentVolumeClaim
{{- end }}

{{/*
abstract: |
  Returns a dict having as keys all the bonds used by machine_deployments.X.network_interfaces, like:
    bond0:
      bond_mode: 802.3ad
      first_phy_interface: ens1f0
    bond10:
      bond_mode: 802.3ad
      first_phy_interface: ens10f0

values: |
  tuple $ $machine_network_interfaces | include "dictOfBonds"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          ens1f0:
            bond_mode: 802.3ad
            bond: bond0
          ens1f1:
            bond_mode: 802.3ad
            bond: bond0
          ens10f0:
            bond_mode: 802.3ad
            bond: bond10
          ens10f1:
            bond_mode: 802.3ad
            bond: bond10

  Inside Metal3DataTemplateSpec-MD named template:
    bonds:
    {{ range $machine_network_interface_bond_name, $machine_network_interface_bond_def := fromYaml (tuple $ $machine_network_interfaces | include "dictOfBonds") }}
    - id: {{ $machine_network_interface_bond_name }}
    {{ end }}

return: |
  Dict with all bonds as keys iterated:
    bonds:
    - id: bond0
    - id: bond10
*/}}
{{- define "dictOfBonds" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond_dict := dict -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{/* we save the bond_mode for bond X from the first interface found to have bond X set */}}
    {{- $machine_network_interface_bond := dig "bond" "no_bond" $machine_network_interface_def -}}
    {{- if not (hasKey $machine_network_interface_bond_dict $machine_network_interface_bond) -}}
      {{- $_ := set $machine_network_interface_bond_dict $machine_network_interface_bond (dict "bond_mode" (dig "bond_mode" "no_bond_mode" $machine_network_interface_def)) -}}
      {{- $machine_network_interface_bond_dict := mergeOverwrite $machine_network_interface_bond_dict (dict $machine_network_interface_bond (dict "first_phy_interface" $machine_network_interface_name)) -}}
    {{- end -}}
{{- end -}}
{{- $machine_network_interface_bond_dict | toYaml -}}
{{- end -}}

{{/*
abstract: |
  Returns a list of all interfaces that are part of same bond

values: |
  tuple $ $machine_network_interfaces $machine_network_interface_bond_name | include "listOfInterfacesPerBond"

usage: |
  In values.yaml:
    machine_deployments:
      md0:
        :
        network_interfaces:
          ens1f0:
            bond_mode: 802.3ad
            bond: bond0
          ens1f1:
            bond_mode: 802.3ad
            bond: bond0

  Inside Metal3DataTemplateSpec-MD named template:
    bondLinks:
      {{ range $machine_network_interface_per_bond := (tuple $ $machine_network_interfaces "bond0" | include "listOfInterfacesPerBond"  | split ",") }}
      - {{ $machine_network_interface_per_bond }}
      {{ end }}

return: |
  List items for all interfaces using a specific bond:
    bondLinks:
      - ens1f0
      - ens1f1
*/}}
{{- define "listOfInterfacesPerBond" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond := index . 2 -}}
{{- $machine_network_interface_list := list -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{/* check if interface's bond is for the one of interest and save interface name in list of bond physical components if so */}}
    {{- if eq (dig "bond" "no_bond" $machine_network_interface_def) $machine_network_interface_bond -}}
        {{- $machine_network_interface_list = append $machine_network_interface_list $machine_network_interface_name -}}
    {{- end -}}
{{- end -}}
{{ join "," $machine_network_interface_list }}
{{- end -}}

{{/*
Return a list of all VLAN IDs that are configured on same bond
-- Currently not working

{{- define "listOfVlansPerBond" -}}
{{- $envAll := index . 0 -}}
{{- $machine_network_interfaces := index . 1 -}}
{{- $machine_network_interface_bond := index . 2 -}}
{{- $machine_network_interface_vlan_list := list -}}
{{- range $machine_network_interface_name, $machine_network_interface_def := $machine_network_interfaces -}}
    {{- range $machine_network_interface_per_bond := (tuple $ $machine_network_interfaces $machine_network_interface_bond | include "listOfInterfacesPerBond"  | split ",") -}}
        {{- if eq $machine_network_interface_name $machine_network_interface_per_bond -}}
            {{- range $machine_network_interface_vlan := (dig "id" "no_id" (dig "vlans" "no_vlans" $machine_network_interface_def | fromJson)) -}}
                {{- if not (hasKey $machine_network_interface_vlan_list $machine_network_interface_vlan) -}}
                    {{- $machine_network_interface_vlan_list = append $machine_network_interface_vlan_list $machine_network_interface_vlan -}}
                {{- end -}}
            {{- end -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{ join "," $machine_network_interface_vlan_list }}
{{- end -}}
*/}}

{{/*
Create the resolv.conf file
*/}}
{{- define "resolv_conf" -}}
{{- if eq .Values.capi_providers.infra_provider "capd" }}
- path: /etc/resolv.conf
  owner: root
  permissions: "0644"
  content: |
    nameserver {{ .Values.mgmt_cluster_external_ip }}
{{- else }}
- path: /etc/systemd/resolved.conf
  content: |
    [Resolve]
    DNS={{ .Values.mgmt_cluster_external_ip }}
    Domains=~{{ .Values.mgmt_cluster_external_domain }}
{{- end }}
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
