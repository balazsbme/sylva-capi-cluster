{{/*
Define Kubeadm debug aliases for node as a list of commands.

Usage:

    tuple "md" | include "kubeadm-alias-commands"
*/}}
{{- define "kubeadm-alias-commands" -}}
{{- $node_type := index . 0 -}}
{{- if (eq $node_type "md") }} {{/* NOTE: MD node kubeconfig has restricted RBAC */}}
- echo 'alias kubectl="KUBECONFIG=/etc/kubernetes/kubelet.conf kubectl"' >> /root/.bashrc
{{- else if (eq $node_type "cp") }}
- echo 'alias kubectl="KUBECONFIG=/etc/kubernetes/admin.conf kubectl"' >> /root/.bashrc
{{- end }}
{{- end }}

{{- define "containerd-config.toml-registry-config" }}
c=/etc/containerd/config.toml

# Remove default mirroring configuration for k8s.gcr.io as it can't coexist with registry config dir
sed -i '/k8s.gcr.io/d' $c
if ! grep -q "config_path *=.*/etc/containerd/registry.d" $c; then
  cp $c $c.orig
  if ! grep -q  '"io.containerd.grpc.v1.cri".registry\]' $c ; then
    # we add the missing section
    echo '[plugins."io.containerd.grpc.v1.cri".registry]' >> $c
    echo '  config_path = "/etc/containerd/registry.d"' >> $c
  else
    # we assume that it's a recent containerd config file, already having config_path set for this section
    sed -i -e '/io.containerd.grpc.v1.cri".registry\]/ { n; s|config_path.*|config_path = "/etc/containerd/registry.d"| }' $c
  fi
fi
systemctl daemon-reload
systemctl restart containerd.service
{{ end -}}
