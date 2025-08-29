{{- define "capd-cabpr-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  registrationMethod: internal-first
  agentConfig:
    # TODO: test a rke2-capd deployment with cis_profile: "cis" to see what breaks
    # excluding from rke2-capd for now
    cisProfile: null
    kubelet:
      extraArgs:
          eviction-hard: "nodefs.available<0%,nodefs.inodesFree<0%,imagefs.available<0%"
    ntp: null {{/* CAPD infra provider does not support NTP configuration for RKE2ControlPlane.spec.agentConfig */}}
  serverConfig:
    (prepend)tlsSan:
      - localhost
      - 127.0.0.1
    disableComponents:
      (append)kubernetesComponents:
        - cloudController
    kubeAPIServer:
      (append)extraArgs:
        - "anonymous-auth=true"
  (append)preRKE2Commands:
    - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
{{- end }}

{{- define "capo-cabpr-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  agentConfig:
    kubelet:
      extraArgs:
        provider-id: "openstack:///{{`{{ ds.meta_data.uuid }}`}}"
  {{- if and $envAll.Values.cluster_public_ip (not (eq $envAll.Values.cluster_public_ip $envAll.Values.cluster_virtual_ip)) }}
  serverConfig:
    (prepend)tlsSan:
      - {{ $envAll.Values.cluster_virtual_ip }}
  {{- end }}
  (append)preRKE2Commands:
    - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
    {{- if eq $envAll.Values.agent_config_format "ignition" }}
    - |
      export PROVIDER_ID=$(curl -s -x "" http://169.254.169.254/openstack/latest/meta_data.json| grep -oP "(?<=\"uuid\": \")[a-z0-9\-]*(?=\")")
    - 'sed -i "s/{{`{{ ds.meta_data.uuid }}`}}/$PROVIDER_ID/g" /etc/rancher/rke2/config.yaml'
    {{- end }}
  {{/* workaround for the fact that CABPR v0.2.0 RKE2ControlPlane.spec.agentConfig.nodeAnnotations does not result in node annotations for CAPO infra; see https://gitlab.com/sylva-projects/sylva-core/-/issues/417#note_1696524256 */}}
  {{- $cp_rke2_nodeAnnotations := mergeOverwrite (deepCopy $envAll.Values.rke2.nodeAnnotations) ($envAll.Values.control_plane.rke2.nodeAnnotations | default dict) -}}
  {{- if $cp_rke2_nodeAnnotations }}
  (append)postRKE2Commands:
    {{ range $node_annotation_key, $node_annotation_value := $cp_rke2_nodeAnnotations }}
    - /var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml annotate node $(hostname) {{ printf "%s=\"%s\"" $node_annotation_key $node_annotation_value }}
    {{- end -}}
  {{- end }}
{{- end }}

{{- define "capv-cabpr-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  agentConfig:
    kubelet:
      extraArgs:
        cloud-provider: external
  serverConfig:
    disableComponents:
      kubernetesComponents:
        - "cloudController"
  (append)preRKE2Commands:
    - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
{{- end }}

{{- define "capone-cabpr-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  agentConfig:
    kubelet:
      extraArgs:
        cloud-provider: external
  serverConfig:
    disableComponents:
      kubernetesComponents:
        - cloudController
  (append)preRKE2Commands:
    - echo "Preparing RKE2 bootstrap" > /var/log/my-custom-file.log
    - (RETRY=60; while ! nslookup get.rke2.io; do ((--RETRY)) || break; sleep 5; done)
{{- end }}

{{- define "capm3-cabpr-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  agentConfig:
    kubelet:
      extraArgs:
        provider-id: "metal3://{{`{{ ds.meta_data.providerid }}`}}"
    nodeName: {{`'{{ ds.meta_data.local_hostname }}'`}}
    {{- if $envAll.Values.enable_longhorn }}
    nodeLabels:
      node.longhorn.io/create-default-disk: "config"
    {{- end }}
  (append)preRKE2Commands:
    {{- if eq $envAll.Values.agent_config_format "ignition" }}
    - | {{ include "rke2-configdrive-ignition" $envAll | nindent 6 }}
    {{- end }}
    {{- if ne $envAll.Values.agent_config_format "ignition" }}
    - | {{ tuple "false" $envAll.Values.capm3.dns_servers | include "shell-opensuse-dns" | nindent 6 }}
    {{- end }}
    {{- if $envAll.Values.enable_longhorn }}
    - | {{ include "shell-longhorn-mounts" $envAll | nindent 6 }}
    {{- end }}
  (append)postRKE2Commands:
    - | {{ include "clean-ironic-efi-boot-options" . | nindent 6 }}
{{- end }}
