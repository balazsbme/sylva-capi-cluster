{{- define "EKSConfigTemplateSpec" -}}
kubeletExtraArgs:
node-labels: "rudimk.com/workload-kind=system"
files:
- append: true
  contentFrom:
    secret:
      key: value
      name: worker-private-efficient
  path: /root/worker-private-efficient.sh
  owner: "root:root"
  permissions: "0770"
preBootstrapCommands:
- bash /root/worker-private-efficient.sh
{{- end }}
