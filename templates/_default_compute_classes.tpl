{{- define "grub_hugepages" }}
bootcmd:
  - if [ ! -f "/var/lib/grub-init" ]; then
  - touch "/var/lib/grub-init"
  - current_grub=$(grep '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub | tail -1 | sed -e "s/^[^=]*=[\"']\\?//" -e "s/['\"]$//")
  - total_ram=$(awk '/MemTotal/ { printf "%.0f \n", $2/1024 }' /proc/meminfo)
  - available_mem=$(( $total_ram / 100 * 85 - 2 *  {{ .params.hugepagesz_2M }}))
  - max_hp_1G=$(( ($available_mem / 1024) + ($available_mem % 1024 > 0) ))
  - hp_1g=$(( $max_hp_1G < {{ .params.hugepagesz_1G }} ? $max_hp_1G : {{ .params.hugepagesz_1G }} ))
  - next_grub="$current_grub iommu=pt intel_iommu=on hugepagesz=2M hugepages={{ .params.hugepagesz_2M | default 0 }} hugepagesz=1G hugepages=$hp_1g default_hugepagesz={{ .params.default_hugepagesz | default "2M" }} transparent_hugepage=never"
  - sed -i -e '/GRUB_TIMEOUT=5/ d' /etc/default/grub
  - sed -i -e '/^GRUB_CMDLINE_LINUX_DEFAULT=/ d' /etc/default/grub
  - echo "GRUB_RECORDFAIL_TIMEOUT=1" >> /etc/default/grub
  - echo "GRUB_CMDLINE_LINUX_DEFAULT=\"$next_grub\"" >> /etc/default/grub
  - update-grub
  - cloud-init clean --reboot
  - fi
{{- end }}

{{- define "kubelet_cpu_pinning" }}
cpu-manager-policy: static
feature-gates: CPUManager=true
kube-reserved: cpu=1
system-reserved: cpu=1
{{- end }}

{{- define "default_compute_classes" }}
{{- $envAll := index . 0 -}}
{{- $compute_class := index . 1 -}}

basic:
  agentConfig:
    kubelet:
      extraArgs: {}
    nodeLabels: {}
    additionalUserData:
      config: {}

intensive:
  agentConfig:
    kubelet:
      extraArgs:
    {{- if $compute_class.params.cpu_pinning }}
        {{- include "kubelet_cpu_pinning" . | indent 8 }}
    nodeLabels:
      cpumanager: "true"
    {{- end }}
    additionalUserData:
      config: {{- include "grub_hugepages" $compute_class | indent 8 }}
sr-iov:
  agentConfig:
    kubelet:
      extraArgs:
    {{- if $compute_class.params.cpu_pinning }}
        {{- include "kubelet_cpu_pinning" . | indent 8 }}
        topology-manager-policy: {{ $compute_class.params.topology_manager_policy }}
        topology-manager-scope: pod
    nodeLabels:
      cpumanager: "true"
    {{- end }}
    additionalUserData:
      config: {{- include "grub_hugepages" $compute_class | indent 8 }}
dpdk:
  agentConfig:
    kubelet:
      extraArgs:
    {{- if $compute_class.params.cpu_pinning }}
        {{- include "kubelet_cpu_pinning" . | indent 8 }}
        topology-manager-policy: {{ $compute_class.params.topology_manager_policy }}
        topology-manager-scope: pod
    nodeLabels:
      cpumanager: "true"
    {{- end }}
    additionalUserData:
      config: {{- include "grub_hugepages" $compute_class | indent 8 }}
  post_bootstrap_commands:
  {{- range $compute_class.params.pci_devices }}
    - dpdk-devbind.py --bind=vfio-pci {{ . }}
  {{- end }}
{{- end }}
