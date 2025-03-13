{{/*
Define RKE2 debug aliases for node as a list of commands.

Usage:

    tuple "cp" | include "rke2-alias-commands"
*/}}
{{- define "rke2-alias-commands" -}}
{{- $node_type := index . 0 -}}
- echo 'alias ctr="/var/lib/rancher/rke2/bin/ctr --namespace k8s.io --address /run/k3s/containerd/containerd.sock"' >> /root/.bashrc
- echo 'alias crictl="/var/lib/rancher/rke2/bin/crictl --runtime-endpoint unix:///run/k3s/containerd/containerd.sock"' >> /root/.bashrc
{{- if (eq $node_type "md") }} {{/* NOTE: MD node kubeconfig has restricted RBAC */}}
- echo 'alias kubectl="KUBECONFIG=/var/lib/rancher/rke2/agent/kubelet.kubeconfig /var/lib/rancher/rke2/bin/kubectl"' >> /root/.bashrc
{{- else if (eq $node_type "cp") }}
- echo 'alias kubectl="KUBECONFIG=/etc/rancher/rke2/rke2.yaml /var/lib/rancher/rke2/bin/kubectl"' >> /root/.bashrc
- alias kubectl="KUBECONFIG=/etc/rancher/rke2/rke2.yaml /var/lib/rancher/rke2/bin/kubectl"  # Bootstrap rke2 script needs kubectl
{{- end }}
{{- end }}

{{/*
Check the Linux distributor is openSUSE and configure DNS in /etc/sysconfig/network/config_path.

Usage:

    tuple $assign_dns_from_dhcp $dns_servers | include "shell-opensuse-dns"

- whenever $assign_dns_from_dhcp is equal to string "true", then only "netconfig update -f" is used, while NETCONFIG_DNS_POLICY is set to the (default) value "auto"; see https://gitlab.com/sylva-projects/sylva-elements/helm-charts/sylva-capi-cluster/-/merge_requests/199#note_1677434793,
- whenever $assign_dns_from_dhcp is not equal to string "true", then NETCONFIG_DNS_STATIC_SERVERS and NETCONFIG_DNS_POLICY are set to the values of $dns_servers and "STATIC", respectively.
*/}}
{{- define "shell-opensuse-dns" -}}
{{- $assign_dns_from_dhcp := index . 0 -}}
{{- $dns_servers:= index . 1 -}}

OS_DISTRIBUTOR=$(lsb_release -i | awk -F ' ' '{print $3}')
if [ "${OS_DISTRIBUTOR}" = "openSUSE" ] || [ "${OS_DISTRIBUTOR}" = "SUSE" ]; then
  ASSIGN_DNS_FROM_DHCP={{ $assign_dns_from_dhcp }}
  # for SUSE OS, the NETCONFIG_DNS_STATIC_SERVERS needs to be of form "1.1.1.1 8.8.8.8 8.8.4.4" if more IPs are to be used
  DNS_STATIC_SERVERS="{{ $dns_servers | join " " }}"
  DNS_POLICY="auto"
  if [ ! "${ASSIGN_DNS_FROM_DHCP}" = "true" ]; then
    DNS_POLICY="STATIC"
    sed -i "s/NETCONFIG_DNS_STATIC_SERVERS=.*/NETCONFIG_DNS_STATIC_SERVERS=\"${DNS_STATIC_SERVERS}\"/" /etc/sysconfig/network/config
  fi
    sed -i "s/NETCONFIG_DNS_POLICY=.*/NETCONFIG_DNS_POLICY=${DNS_POLICY}/" /etc/sysconfig/network/config
    netconfig update -f
fi
{{- end -}}

{{/*
Check the air_gapped RKE2 version matches the requested one and the present of rke2_artifacts
*/}}
{{- define "check-rke2-version" -}}
if [ -d /opt/rke2-artifacts ]; then
  tar -zxvf /opt/rke2-artifacts/rke2.linux-amd64.tar.gz bin/rke2
  rke2version=$(./bin/rke2 -v | head -1 | cut -d " " -f 3)
  if [ "$rke2version" != "{{ .Values.k8s_version }}" ]; then
    {{- if .Values.air_gapped  }}
    echo "ERROR: Local RKE2 version $rke2version is different than the expected {{ .Values.k8s_version }}" && exit 1
    {{- else }}
    echo "WARNING: Ignoring local RKE2 artifacts because local version $rke2version is different than the expected {{ .Values.k8s_version }}"
    mv /opt/rke2-artifacts/rke2.linux-amd64.tar.gz /opt/rke2-artifacts/rke2-wrong-version.linux-amd64.tar.gz
    rm -rf bin/rke2
    {{- end  }}
  else
    echo "exporting INSTALL_RKE2_ARTIFACT_PATH so that RKE2 installation will be done from binaries in /opt/rke2-artifacts"
    export INSTALL_RKE2_ARTIFACT_PATH=/opt/rke2-artifacts
  fi
fi
{{- end -}}
