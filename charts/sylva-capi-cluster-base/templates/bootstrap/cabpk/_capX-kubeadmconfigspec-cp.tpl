{{- define "capd-cabpk-controlplane-resource-overlay" }}
spec:
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          eviction-hard: nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%
          register-with-taints: ""
    joinConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          eviction-hard: nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%
          register-with-taints: ""
    clusterConfiguration:
      apiServer:
        (prepend)certSANs:
          - localhost
          - 127.0.0.1
      controllerManager:
        extraArgs:
          enable-hostpath-provisioner: "true"
    (delete)ntp: null
{{- end }}

{{- define "capo-cabpk-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  machineTemplate:
    metadata:
      labels:
        health-check: control-plane
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          provider-id: openstack:///{{`{{ ds.meta_data.uuid }}`}}
        name: {{`'{{ ds.meta_data.name }}'`}}
    joinConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          provider-id: openstack:///{{`{{ ds.meta_data.uuid }}`}}
        name: {{`'{{ ds.meta_data.name }}'`}}
    clusterConfiguration:
      apiServer:
        (append)certSANs:
          {{- if and $envAll.Values.cluster_public_ip (not (eq $envAll.Values.cluster_public_ip $envAll.Values.cluster_virtual_ip)) }}
          - {{ $envAll.Values.cluster_virtual_ip }}
          {{- else }}
          []
          {{- end }}
{{- end }}

{{- define "capv-cabpk-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  machineTemplate:
    metadata:
      labels:
        health-check: control-plane
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        criSocket: /var/run/containerd/containerd.sock
        kubeletExtraArgs:
          cloud-provider: external
        name: {{`'{{ ds.meta_data.hostname }}'`}}
    joinConfiguration:
      nodeRegistration:
        criSocket: /var/run/containerd/containerd.sock
        kubeletExtraArgs:
          cloud-provider: external
        name: {{`'{{ ds.meta_data.hostname }}'`}}
    clusterConfiguration:
      apiServer:
        (append)certSANs:
          - {{ $envAll.Values.cluster_virtual_ip }}
        extraArgs:
          cloud-provider: external
      controllerManager:
        extraArgs:
          cloud-provider: external
    (append)preKubeadmCommands:
      - hostname {{`"{{ ds.meta_data.hostname }}"`}}
      - echo "::1         ipv6-localhost ipv6-loopback" >/etc/hosts
      - echo "127.0.0.1   localhost" >>/etc/hosts
      - echo "127.0.0.1  {{`{{ ds.meta_data.hostname }}`}}" >>/etc/hosts
      - echo {{`"{{ ds.meta_data.hostname }}"`}} >/etc/hostname
      - update-ca-certificates
    (append)users:
      - name: capv
        sshAuthorizedKeys:
          - {{ $envAll.Values.capv.ssh_key }}
        sudo: ALL=(ALL) NOPASSWD:ALL
{{- end }}

{{- define "capone-cabpk-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  machineTemplate:
    metadata:
      labels:
        health-check: control-plane
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          cloud-provider: external
    joinConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          cloud-provider: external
    clusterConfiguration:
      apiServer:
        (append)certSANs:
          - {{ $envAll.Values.cluster_virtual_ip }}
        extraArgs:
          cloud-provider: external
          kubelet-preferred-address-types: InternalIP,ExternalIP
      controllerManager:
        extraArgs:
          cloud-provider: external
{{- end }}

{{- define "capm3-cabpk-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          provider-id: metal3://{{`{{ ds.meta_data.providerid }}`}}
        name: {{`'{{ ds.meta_data.local_hostname }}'`}}
    joinConfiguration:
      nodeRegistration:
        kubeletExtraArgs:
          provider-id: metal3://{{`{{ ds.meta_data.providerid }}`}}
        name: {{`'{{ ds.meta_data.local_hostname }}'`}}
    (append)preKubeadmCommands:
      - hostname {{`"{{ ds.meta_data.local_hostname }}"`}}
      - | {{ tuple "false" $envAll.Values.capm3.dns_servers | include "shell-opensuse-dns" | nindent 8 }}
      {{- if $envAll.Values.enable_longhorn }}
      - | {{ include "shell-longhorn-mounts" $envAll | nindent 8 }}
      {{- end }}
    (append)postKubeadmCommands:
      - | {{ include "clean-ironic-efi-boot-options" . | nindent 8 }}
{{- end }}
