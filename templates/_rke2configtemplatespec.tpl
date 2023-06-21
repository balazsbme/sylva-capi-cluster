{{- define "RKE2ConfigTemplateSpec" }}
agentConfig:
  cisProfile: {{ .Values.cis_profile }}
  version: {{ .Values.k8s_version }}
  airGapped: {{ .Values.air_gapped }}
  kubelet:
    extraArgs:
{{ if eq .Values.capi_providers.infra_provider "capd" }}
      # TODO: confirm for CAPD
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
     - "provider-id=openstack:///{{`{{ ds.meta_data.uuid }}`}}"
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
      # TODO: confirm for CAPV
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
      # https://gitlab.com/sylva-projects/sylva-core/-/merge_requests/368/diffs
      - provider-id=metal3://{{`{{ ds.meta_data.uuid }}`}}
{{ end }}
{{ if eq .Values.capi_providers.infra_provider "capd" }}
  # TODO: confirm agentConfig.nodeName for CAPD
{{ else if eq .Values.capi_providers.infra_provider "capo" }}
  # TODO: confirm agentConfig.nodeName for CAPO
{{ else if eq .Values.capi_providers.infra_provider "capv" }}
  nodeName: {{`"{{ ds.meta_data.hostname }}"`}}
{{ else if eq .Values.capi_providers.infra_provider "capm3" }}
  nodeName: {{`"{{ ds.meta_data.local_hostname }}"`}}
{{ end }}
{{- if .Values.ntp }}
  ntp:
{{ .Values.ntp | toYaml | indent 4 }}
{{- end }}
files:
{{ $rke2ctfiles := list }}
{{ $rke2ctfiles = include "rke2_config_toml" . | append $rke2ctfiles -}}
{{- if .Values.capi_rancher_import }}
    {{- $rke2ctfiles = include "resolv_conf" . | append $rke2ctfiles -}}
{{- end }}
{{- if (.Values.registry_mirrors | dig "hosts_config" "") }}
    {{- $rke2ctfiles = include "registry_mirrors" . | append $rke2ctfiles -}}
{{- end }}
{{- if .Values.proxies.http_proxy }}
    {{- $rke2ctfiles = include "rke2_agent_containerd_proxy" . | append $rke2ctfiles -}}
{{- end }}
{{- if $rke2ctfiles -}}
    {{- range $rke2ctfiles -}}
        {{ . | indent 2 }}
    {{- end }}
{{- else }}
        []
{{- end }}
preRKE2Commands:
{{- if .Values.proxies.http_proxy }}
  - export HTTP_PROXY={{ .Values.proxies.http_proxy }}
  - export HTTPS_PROXY={{ .Values.proxies.https_proxy }}
  - export NO_PROXY={{ .Values.proxies.no_proxy }}
{{- end }}
{{- if eq .Values.capi_providers.infra_provider "capd" }}
  {{- if not .Values.proxies.http_proxy }}
  []
  {{- end }}
{{- else if .Values.capi_rancher_import }}
  - systemctl restart systemd-resolved
{{- else if and (eq .Values.capi_providers.infra_provider "capo") (not .Values.proxies.http_proxy) }}
  []
{{ end }}
{{- if eq .Values.capi_providers.infra_provider "capv" }}
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/vmware/rke2configtemplate.yaml
{{- else if eq .Values.capi_providers.infra_provider "capm3" }}
  - sleep 30 # fix to give OS time to become ready, per https://github.com/rancher-sandbox/cluster-api-provider-rke2/blob/main/samples/metal3/sample-cluster.yaml
  - netplan apply
  - INSTALL_RKE2_ARTIFACT_PATH=/opt/rke2 INSTALL_RKE2_VERSION={{ .Values.k8s_version }} INSTALL_RKE2_TYPE=agent sh /opt/rke2/install.sh
{{ end }}
{{- end }}
