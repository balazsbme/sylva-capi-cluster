{{/*
get_node_class_argument
Output arguments's definition as a YAML dict of the named node class
*/}}
{{- define "get_node_class_argument" }}
{{- $envAll := index . 0 -}}
{{- $argument := index . 1 -}}
{{- $node_class_name := index . 2 -}}

{{- $target_node_class_name := printf "%s" ($node_class_name | default $envAll.Values.default_node_class)  -}}

{{- if hasKey $envAll.Values.node_classes $target_node_class_name }}
    {{- $current_node_class := get $envAll.Values.node_classes $target_node_class_name -}}

    {{- if hasKey $current_node_class $argument }}
        {{- $current_node_class_key := get $current_node_class $argument -}}
        {{- $current_node_class_key | toYaml -}}

    {{- else }}
    {{- printf "DEBUG: node class name '%s' has no key '%s'" $target_node_class_name $argument | fail }}
    {{- end }}

{{- else }}
  {{- printf "DEBUG: node class name '%s' doesn't exist" $target_node_class_name | fail }}
{{- end }}
{{- end }}

{{/*
get_node_class_grub_command
Update grub to configure hugepage and add extra option to GRUB_CMDLINE_LINUX
*/}}
{{- define "get_node_class_grub_command" -}}
{{- $envAll := index . 0 -}}
{{- $node_class_name := index . 1 -}}
{{- $grub := tuple $envAll "kernel_cmdline" $node_class_name | include "get_node_class_argument" | fromYaml -}}
{{/* Get current grub by merging values grub and default grub*/}}
{{- $default_grub := dict "extra_options" "" "hugepages" (dict "enabled" false "hugepagesz_2M" 0 "hugepagesz_1G" 0 "default_size" "2M") -}}
{{- $current_grub := mergeOverwrite $default_grub $grub -}}
{{/* set used variables*/}}
{{- $hugepages_default_size := get (get $current_grub "hugepages") "default_size" -}}
{{- $hugepages_enabled := get (get $current_grub "hugepages") "enabled" -}}
{{- $grub_extra_options := $current_grub.extra_options -}}
{{- $hugepagesz_2M := 0 -}}
{{- $hugepagesz_1G := 0 -}}
{{- $non_hugepages_minimum_memory_gb := 0 -}}
{{- $grub_system_cores := ($current_grub.reserved_system_cores | int) | default 0 -}}
{{- if $hugepages_enabled -}}
{{- $hugepagesz_2M = get (get $current_grub "hugepages") "hugepagesz_2M" -}}
{{- $hugepagesz_1G = get (get $current_grub "hugepages") "hugepagesz_1G" -}}
{{- $non_hugepages_minimum_memory_gb = tuple $envAll "non_hugepages_minimum_memory_gb" $node_class_name | include "get_node_class_argument" -}}
{{- end -}}
{{/*  Only reboot if HugePages is enabled or Kernel has extra options */}}
{{- if or (or (eq $hugepages_enabled true) (ne $grub_extra_options "")) (ne $grub_system_cores 0) -}}
if [ ! -f "/var/lib/grub-init" ]; then
  {{- if (ne $grub_system_cores 0) }}
  /var/lib/python/define_isolated_cpus.py --reserved-system-cores {{ $grub_system_cores }}  --output-file /var/lib/misc-sylva/cpus_config
  {{- end }}
  touch "/var/lib/grub-init"
  total_ram=$(awk '/MemTotal/ { printf "%.0f", $2/1024 }' /proc/meminfo)
  hugepages_mem=$(( 2 * {{ $hugepagesz_2M }} + 1024 * {{ $hugepagesz_1G }} ))
  system_mem=$(( 1024 * {{ $non_hugepages_minimum_memory_gb }} ))
  
  if [ $((hugepages_mem + system_mem)) -ge $total_ram ]; then 
    echo "ERROR: The combined hugepages and non-hugepages minimum memory exceeds total memory! ($hugepages_mem hugepages + $system_mem non-hugepages minimum > $total_ram total)" && exit 1
  fi
  next_grub="{{ $grub_extra_options }} hugepagesz=1G hugepages={{ $hugepagesz_1G }} hugepagesz=2M hugepages={{ $hugepagesz_2M }} default_hugepagesz={{ $hugepages_default_size }} transparent_hugepage=never"

  sed -i -e '/GRUB_TIMEOUT=5/ d' /etc/default/grub
  current_grub_cmdline_linux_default=$(grep '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub | tail -1 | sed -e "s/^[^=]*=[\"']\\?//" -e "s/['\"]$//")
  sed -i -e '/^GRUB_CMDLINE_LINUX_DEFAULT=/ d' /etc/default/grub
  echo "GRUB_RECORDFAIL_TIMEOUT=1" >> /etc/default/grub
  if [ -f "/var/lib/misc-sylva/cpus_config" ]; then
    kernel_cpu_args=$(grep cmdline /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
    status=$(grep status /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
    if echo "$status" | grep -q "error" ; then
      echo "CPU isolation error "$status
      echo "Cloud init error"
      exit 1
    fi
    echo "GRUB_CMDLINE_LINUX_DEFAULT=\"$current_grub_cmdline_linux_default $next_grub $kernel_cpu_args\"" >> /etc/default/grub
  else
    echo "GRUB_CMDLINE_LINUX_DEFAULT=\"$current_grub_cmdline_linux_default $next_grub\"" >> /etc/default/grub
  fi

  if type grub2-mkconfig >/dev/null; then
    GRUB_MKCONFIG="grub2-mkconfig"
  else
    GRUB_MKCONFIG="grub-mkconfig"
  fi
  if [ -d /boot/grub2 ]; then
    GRUB_CFG=/boot/grub2/grub.cfg
  else
    GRUB_CFG=/boot/grub/grub.cfg
  fi
  $GRUB_MKCONFIG -o $GRUB_CFG

  echo "cloud-init clean issued at: $(date -Iseconds)"
  cloud-init clean --reboot
  sleep 86400  # ensure that this script does not finish before the reboot is effective, to make sure that following modules won't be executed by cloud-init before it receives the SIGTERM signal
fi
{{- else -}}
echo "No update" > /var/lib/grub-init
{{- end -}}
{{- end }}

{{- define "kubelet_reserved_system_cpus" -}}
{{- $envAll := index . 0 }}
{{- $node_class_name := index . 1 }}
{{- $node_type := index . 2 }}
{{- $grub := tuple $envAll "kernel_cmdline" $node_class_name | include "get_node_class_argument" | fromYaml }}
{{- $grub_reserved_system_cores := ($grub.reserved_system_cores | int) | default 0 }}
{{- $default_msg := "To dedicate cpu set for OS system daemon and kubernetes system daemon you can configure value: node_class/kernel_cmdline/reserved_system_cores" -}}
{{- if (ne $grub_reserved_system_cores 0) }}
if [ -f "/var/lib/misc-sylva/cpus_config" ]; then
  kernel_cpus=$(grep kernel_cpus /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
  status=$(grep status /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
  echo "reservedSystemCPUs: \"$kernel_cpus\"" 
  if echo "$status" | grep -q "error" ; then
    echo "CPU isolation error "$status
    echo "Cloud init error"
    exit 1
  else
    echo "reservedSystemCPUs: \"$kernel_cpus\"" >> /var/lib/rancher/rke2/server/kubelet-configuration-file.yaml
    if [ "$node_type" = "control-node" ]; then
      systemctl restart rke2-server
    elif [ "$node_type" = "worker" ]; then
      systemctl restart rke2-agent
  fi
else
  echo {{ $default_msg }}
fi
{{- else }}
echo {{ $default_msg }}
{{- end }}
{{- end -}}

