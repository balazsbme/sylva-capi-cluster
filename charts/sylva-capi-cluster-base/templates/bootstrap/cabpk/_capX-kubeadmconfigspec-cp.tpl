{{- define "capd-cabpk-controlplane-resource-overlay" }}
spec:
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: register-with-taints
            value: ""
    joinConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: register-with-taints
            value: ""
    clusterConfiguration:
      apiServer:
        (prepend)certSANs:
          - localhost
          - 127.0.0.1
      controllerManager:
        (append)extraArgs:
          - name: enable-hostpath-provisioner
            value: "true"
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
        (append)kubeletExtraArgs:
          - name: provider-id
            value: openstack:///{{`{{ ds.meta_data.uuid }}`}}
        name: {{`'{{ ds.meta_data.name }}'`}}
    joinConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: provider-id
            value:: openstack:///{{`{{ ds.meta_data.uuid }}`}}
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
        (append)kubeletExtraArgs:
          - name: cloud-provider
            value: external
        name: {{`'{{ ds.meta_data.hostname }}'`}}
    joinConfiguration:
      nodeRegistration:
        criSocket: /var/run/containerd/containerd.sock
        (append)kubeletExtraArgs:
          - name: cloud-provider
            value: external
        name: {{`'{{ ds.meta_data.hostname }}'`}}
    clusterConfiguration:
      apiServer:
        (append)certSANs:
          - {{ $envAll.Values.cluster_virtual_ip }}
        (append)extraArgs:
          - name: cloud-provider
            value: external
      controllerManager:
        (append)extraArgs:
          - name cloud-provider
            value: external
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
        (append)kubeletExtraArgs:
          - name: cloud-provider
            value: external
    joinConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: cloud-provider
            value: external
    clusterConfiguration:
      apiServer:
        (append)certSANs:
          - {{ $envAll.Values.cluster_virtual_ip }}
        (append)extraArgs:
          - name: cloud-provider
            value: external
          - name: kubelet-preferred-address-types
            value: InternalIP,ExternalIP
      controllerManager:
        (append)extraArgs:
          - name: cloud-provider
            value: external
{{- end }}

{{- define "capm3-cabpk-controlplane-resource-overlay" }}
  {{- $envAll := first . -}}
  {{- $controlplane_def := index . 1 -}}

spec:
  kubeadmConfigSpec:
    initConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: provider-id
            value: metal3://{{`{{ ds.meta_data.providerid }}`}}
        name: {{`'{{ ds.meta_data.local_hostname }}'`}}
    joinConfiguration:
      nodeRegistration:
        (append)kubeletExtraArgs:
          - name: provider-id
            value: metal3://{{`{{ ds.meta_data.providerid }}`}}
          - name: node-labels
            value: "metal3.io/uuid={{`{{ ds.meta_data.uuid }}`}}"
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
