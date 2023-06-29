{{- define "base-KubeadmConfigTemplateSpec" }}
joinConfiguration:
  nodeRegistration:
    # TODO-MR46: cascade input parameter to template for MD's kubelet_extra_args
    kubeletExtraArgs: {{ mergeOverwrite (deepCopy .Values.default.kubelet_extra_args) (deepCopy .Values.machine_deployment_default.kubelet_extra_args) | toYaml | nindent 6 }}
ntp: {{ .Values.ntp | toYaml | nindent 2 }}
preKubeadmCommands:
  {{- if and (not (eq .Values.capi_providers.infra_provider "capd")) .Values.capi_rancher_import }}
  - systemctl restart systemd-resolved
  {{- end }}
  {{- if .Values.proxies.http_proxy }}
  - systemctl daemon-reload
  - systemctl restart containerd.service
  {{- end }}
  - echo "Preparing Kubeadm bootstrap" > /var/log/my-custom-file.log
files:
{{- $kubeadmctfiles := list -}}
{{- if .Values.capi_rancher_import -}}
    {{- $kubeadmctfiles = include "resolv_conf" . | append $kubeadmctfiles -}}
{{- end }}
{{- if (.Values.registry_mirrors | dig "hosts_config" "") -}}
    {{-  $kubeadmctfiles = include "registry_mirrors" . | append $kubeadmctfiles -}}
{{- end }}
{{- if .Values.proxies.http_proxy }}
    {{-  $kubeadmctfiles = include "containerd_proxy_conf" . | append $kubeadmctfiles -}}
{{- end }}
{{- if $kubeadmctfiles }}
    {{- range $kubeadmctfiles -}}
        {{ . | indent 2 }}
    {{- end }}
{{- else }}
        []
{{- end }}
users: []
{{- end }}
