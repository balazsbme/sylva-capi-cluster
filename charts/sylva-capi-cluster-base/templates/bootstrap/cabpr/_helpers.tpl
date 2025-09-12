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
Check the air_gapped RKE2 version matches the requested one and the present of rke2_artifacts
*/}}
{{- define "check-rke2-version" -}}
if [ -d /opt/rke2-artifacts ]; then
  cd /opt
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

{{- define "get-cp-file-content" -}}
  {{- $envAll := index . 0 }}
  {{- $fileproperties := index . 1 }}
  {{- $filename := index . 2 }}
  {{- $content_from := "" }}
  {{- if gt (len .) 3 }}
    {{- $content_from = index . 3 }}
  {{- end }}
  {{- $namespace := $envAll.Release.Namespace }}
  {{- $clustername := $envAll.Values.name -}}
  {{- $controlPlaneName := printf "%s-control-plane" $clustername -}}
  {{- if $content_from }}
    {{- $_ := set $fileproperties "contentFrom" (dict $content_from (dict "name" "rke2-cp-files" "key" $filename)) }}
  {{- else }}
    {{- with (lookup (include "getApiVersion" "RKE2ControlPlane") "RKE2ControlPlane" $namespace $controlPlaneName) }}
      {{- range .spec.files }}
        {{- if eq .path $fileproperties.path }}
          {{- $_ := set $fileproperties "content" .content }}
          {{- break -}}
        {{- end }}
      {{- end }}
    {{- end }}
    {{- if (or (not $envAll.Values.freeze_first_node_files) (not $fileproperties.content)) }}
      {{- $files := hasKey $envAll.Subcharts "sylva-capi-cluster-base" | ternary ($envAll.Subcharts | dig "sylva-capi-cluster-base" "Files" dict) $envAll.Files }}
      {{ $_ := set $fileproperties "content" (tpl ($files.Get (printf "files/%s" $filename)) $envAll) }}
    {{- end }}
  {{- end }}
{{ $fileproperties | toYaml }}
{{- end }}

{{- define "rke2-configdrive-ignition" -}}
# set PROVIDER_ID and node-name using configDrive metadata
if ! mount | grep /mnt > /dev/null; then
  mount -L config-2 /mnt
fi
export PROVIDER_ID=$(grep -oP "(?<=\"providerid\": \")[a-z0-9\-/]*(?=\")" /mnt/openstack/latest/meta_data.json)
export NODENAME=$(grep -oP "(?<=\"name\": \")[a-z0-9\-/]*(?=\")" /mnt/openstack/latest/meta_data.json)
sed -i "s|{{`{{ ds.meta_data.providerid }}`}}|$PROVIDER_ID|g" /etc/rancher/rke2/config.yaml
echo "node-name: $NODENAME" | tee -a /etc/rancher/rke2/config.yaml
{{- end -}}
