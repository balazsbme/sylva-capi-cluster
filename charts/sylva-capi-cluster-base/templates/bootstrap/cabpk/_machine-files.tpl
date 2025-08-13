{{/*
Create the Kubernetes manifest for kubeadm VIP .yaml file
*/}}
{{- define "kubernetes_kubeadm_vip" -}}
- {{ include "get-cp-file-content" (tuple .
                                       ( dict "path" "/etc/kubernetes/manifests/kube-vip.yaml"
                                              "owner" "root:root"
                                              "permissions" "0644")
                                       "kube-vip.yaml.tpl"
                                ) | nindent 2 }}
- path: /etc/kube-vip.hosts
  owner: "root:root"
  permissions: "0644"
  content: 127.0.0.1 localhost kubernetes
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

