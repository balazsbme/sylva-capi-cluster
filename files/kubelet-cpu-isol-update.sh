#!/bin/bash

kubelet_server_config_file="/var/lib/rancher/rke2/server/kubelet-configuration-file.yaml"

# Wait for the files to be created 
while [[ ! -f $kubelet_server_config_file || ! -f /var/lib/misc-sylva/cpus_config ]]; do
    echo "waiting for $kubelet_server_config_file..."
    sleep 20
done

kernel_cpus=$(grep kernel_cpus /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')
status=$(grep status /var/lib/misc-sylva/cpus_config | cut -d":" -f 2 | sed 's/^ //')

if echo "$status" | grep -q "error" ; then
    echo "CPU isolation error "$status
    echo "Cloud init error"
    exit 1
else
    if grep -q \"$kernel_cpus\" $kubelet_server_config_file; then
    echo "Kubelet CPU configuration already up to date"
    else
    if grep -q "^reservedSystemCPUs:" $kubelet_server_config_file; then
        sed -i "s/^reservedSystemCPUs:.*/reservedSystemCPUs: $kernel_cpus/" $kubelet_server_config_file
    else
        echo "reservedSystemCPUs: \"$kernel_cpus\"" >> $kubelet_server_config_file
    fi
    echo "Kubelet CPU configuration updated"
    fi
fi
