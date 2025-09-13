{{/*
Expand the name of the chart.
*/}}
{{- define "sylva-capi-cluster.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "sylva-capi-cluster.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "sylva-capi-cluster.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "sylva-capi-cluster.labels" -}}
helm.sh/chart: {{ include "sylva-capi-cluster.chart" . }}
{{ include "sylva-capi-cluster.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "sylva-capi-cluster.selectorLabels" -}}
app.kubernetes.io/name: {{ include "sylva-capi-cluster.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Kernel inotify limits for node
*/}}
{{- define "kernel-inotify-limits" -}}
echo "fs.inotify.max_user_watches = 1048576" >> /etc/sysctl.conf
echo "fs.inotify.max_user_instances = 1024" >> /etc/sysctl.conf
sysctl --system
{{- end }}

{{/*********** Adds management services names in /etc/hosts so that OS can resolve names of those services
For example if workload cluster uses harbor of management cluster whose ingress name is harbor.sylva, so such entries with
corresponding management cluster's virtual ip is made in /etc/hosts */}}

{{- define "host-entries" -}}
{{- $values := . -}}
{{- $mgmt_ip := ternary $values.mgmt_cluster_ip $values.cluster_virtual_ip (hasKey $values "mgmt_cluster_ip") -}}
{{- if $values.mgmt_service_names -}}
{{- $service_names :=  compact $values.mgmt_service_names | join " " -}}
echo "{{ $mgmt_ip }} {{ $service_names }}" | tee -a /etc/hosts
{{- else }}
echo "No mgmt_service_names items defined so skipping /etc/hosts entries of nodes"
{{- end }}
{{- end }}

{{- define "shell-longhorn-mounts" -}}
# handle longhorn disk mounts defined via Metal3DataTemplate based on BareMetalHost annotations
{{- if eq .Values.agent_config_format "ignition" }}
sylva_longhorn_disks_base64e=$(grep -oP "(?<=\"sylva_longhorn_disks\": \")[a-zA-Z0-9=]*(?=\")" /mnt/openstack/latest/meta_data.json)
{{- else }}
sylva_longhorn_disks_base64e="{{`{{ds.meta_data.sylva_longhorn_disks}}`}}"
{{- end }}
sylva_longhorn_disks=$(echo "$sylva_longhorn_disks_base64e" | base64 -d)

if [ -n "$sylva_longhorn_disks" ] ; then
  echo "processing Longhorn disk mounts defined by sylvaproject.org/default-longhorn-disks-config BMH annotation"
  disk_mount_paths=$(echo "$sylva_longhorn_disks" | jq -r '.[].path')
  for mnt in $disk_mount_paths; do
    disk=$(echo "$mnt" | awk -F"/var/longhorn/disks/" '{print $2}' | tr _ /)
    dev=/dev/$disk
    echo "longhorn disk $dev -> $mnt"

    # partition disk if not already partitioned
    if [ -z "$(lsblk "$dev" -o FSTYPE -n)" ]; then
      mkfs.ext4 $dev
    else
      echo "$dev is not empty:"
      lsblk "$dev"
    fi

    mkdir -p $mnt
    echo "$dev $mnt ext4 defaults 0 0" | tee -a /etc/fstab
    if ! mount --target $mnt; then
        echo "Failed to mount $dev"
        exit 1
    fi
  done
fi
{{- end -}}

{{- define "clean-ironic-efi-boot-options" -}}
# clean extra ironic boot options to prevent their accumulation on some systems
# removes all BootXXXX entries for "ironic1", except any such entry that would be used as BootCurrent
efibootmgr || true | \
awk '$1=="BootCurrent:" {current=$2}; $1~/^Boot/ && $1!~current && $2=="ironic1" {gsub(/^Boot|[*]$/, "", $1); print $1}' | \
xargs -r -n1 efibootmgr -B -b
{{- end -}}

{{/*

"control-plane-rollout-strategy" Named template

Produces (kubeadmcontrolplane|rke2controlplane).spec.rolloutStrategy

*/}}
{{- define "control-plane-rollout-strategy" -}}
{{- $rolloutStrategy := .Values.control_plane.rolloutStrategy | default dict -}}
{{/* for baremetal, we default maxSurge to 0, to have out-of-the-box support for rolling update without spare hardware */}}
{{/* (we don't do this if control_plane_replicas is 1, it would not make sense) */}}
{{- if (and (not $rolloutStrategy) (.Values.capi_providers.infra_provider | eq "capm3") (not (.Values.control_plane_replicas | int | eq 1))) -}}
  {{- $rolloutStrategy = dict "type" "RollingUpdate" "rollingUpdate" (dict "maxSurge" 0) -}}
{{- end -}}
{{- if .Values.capi_providers.bootstrap_provider | eq "cabpr" -}}
{{/* RKE2ControlPlane.spec.rolloutStrategy.type field is required in --api-version=controlplane.cluster.x-k8s.io/v1beta1, as it has no default value. */}}
rolloutStrategy: {{ $rolloutStrategy | default (dict "type" "RollingUpdate") | toYaml | nindent 2 -}}
{{- else -}}
{{/* KubeadmControlPlane.spec.rolloutStrategy field is not required in --api-version=controlplane.cluster.x-k8s.io/v1beta1 */}}
  {{- if $rolloutStrategy }}
rolloutStrategy: {{ $rolloutStrategy | toYaml | nindent 2 -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{/*
transform_dict_to_list: Transform a dict (key: values )in a list of item (key=value)

Use this function, when the target field is a list and you want the values in your helm chart to be a dict.
This will allow better override of helm chart value and benefit from the functionnality of mergeOverwrite.

Usage:

    $source_list | include "transform_dict_to_list" | fromYamlArray

If dict has key

Values:

    source_list:
      one: thing
      two: stuff

Template:

{{- tuple $source_list | include "transform_dict_to_list" | fromYamlArray }}

Result:

    - one=thing
    - two=stuff

If dict is empty

Values:

    source_list: {}

Template:

{{- tuple $source_list | include "transform_dict_to_list" | fromYamlArray }}


*/}}

{{- define "transform_dict_to_list" }}
{{- $current_list := list -}}
{{ range $dict_key, $dict_value := . }}
{{ $current_list = append $current_list (printf "%s=%v" $dict_key $dict_value) }}
{{ end }}

{{- $current_list | toYaml -}}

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

source /etc/os-release
OS_DISTRIBUTOR="${NAME%% *}"
if [ "${OS_DISTRIBUTOR}" = "openSUSE" ] || [ "${OS_DISTRIBUTOR}" = "SLES" ]; then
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
Define the source for the <customized default disks JSON> Longhorn configuration depending on infrastructure provider
and annotate node with `node.longhorn.io/default-disks-config: <customized default disks JSON>`
depending on bootstrap provider and role, and label node with `node.longhorn.io/create-default-disk: config`,
only for Kubeadm bootstrap provider, due to the fact that in RKE2 templates we've got

  cluster:
    rke2:
      nodeLabels: {}

    control_plane:
      rke2:
        nodeLabels: {}

    machine_deployment_default:
      rke2:
        nodeLabels: {}

    machine_deployments:
      md0:
        rke2:
          nodeLabels: {}

available as chart values that could provide different values, so RKE2ControlPlane.spec.agentConfig.nodeAnnotations
native way of setting node annotations could collide with these cloud-init `kubectl label node $(hostname)` commands

Usage:

    tuple .Values.capi_providers.infra_provider .Values.capi_providers.bootstrap_provider "cp" | include "shell-longhorn-node-metadata"

Result:

    sylva_longhorn_disks_base64e="{{`{{ds.meta_data.sylva_longhorn_disks}}`}}"  # only for capm3
    sylva_longhorn_disks=$(echo "$sylva_longhorn_disks_base64e" | base64 -d)    # only for capm3
    kubectl annotate node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks"
    kubectl label node $(hostname) node.longhorn.io/create-default-disk=config  # only for cabpk

Notes:
- the $sylva_longhorn_disks contents varies depending on the infra_provider, at this time it's only implemented for CAPM3

- for CABPR CP nodes to run `kubectl` during cloud-init (/var/lib/cloud/instance/scripts/runcmd) we use:
    /var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml annotate node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks"
  and for CABPR MD nodes:
    /var/lib/rancher/rke2/bin/kubectl --kubeconfig /var/lib/rancher/rke2/agent/kubelet.kubeconfig annotate node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks"

- for CABPK CP nodes:
    kubectl --kubeconfig /etc/kubernetes/admin.conf annotate node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks"
    kubectl --kubeconfig /etc/kubernetes/admin.conf label node $(hostname) node.longhorn.io/create-default-disk=config
  and for CABPK MD nodes:
    kubectl --kubeconfig /etc/kubernetes/kubelet.conf annotate node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks"
    kubectl --kubeconfig /etc/kubernetes/kubelet.conf label node $(hostname) node.longhorn.io/create-default-disk=config

*/}}
{{- define "shell-longhorn-node-metadata" -}}
{{- $controlplane_or_machinedeployment_def := index . 0 -}}
{{- $kubectl_command := index . 1 -}}

  {{- if (hasKey $controlplane_or_machinedeployment_def "sylva_longhorn_disks") -}}
    {{- $controlplane_or_machinedeployment_def.sylva_longhorn_disks -}}
  {{- else }}
sylva_longhorn_disks="{{ printf "Not implemented for %s, please add storage devices, mount them and annotate node manually" (upper $controlplane_or_machinedeployment_def.infra_provider) }}"
  {{- end -}}

{{/* Wait for nodes prior to annotate them, TODO: we should use "kubectl wait --for=create --timeout 5s" instead, once k8s v1.31 is used or https://github.com/kubernetes/kubernetes/pull/125868 gets backported */}}
max_wait_secs=300
start_time=$(date +%s)

while true; do
  current_time=$(date +%s)
  if [ `expr $current_time - $start_time` -gt $max_wait_secs ]; then
    echo "$(date -Iseconds) Waited for node \"$(hostname)\" to exist for $max_wait_secs seconds without luck. Exiting loop to set Longhorn disks label/annotation. Returning with error."
    exit 1
  fi
  echo "$(date -Iseconds) trying to get current Node"
  if timeout 5s {{ $kubectl_command }} get node $(hostname) --request-timeout "5s" > /dev/null ; then
    echo "$(date -Iseconds) trying to label local node"
    if timeout 5s {{ $kubectl_command }} label --overwrite node $(hostname) node.longhorn.io/create-default-disk=config ; then
      echo "$(date -Iseconds) kubectl label ok"
    else
      echo "$(date -Iseconds) kubectl label nok, retrying..."
      sleep 2
      continue
    fi

    echo "$(date -Iseconds) trying to annotate local node"
    if timeout 5s {{ $kubectl_command }} annotate --overwrite node $(hostname) node.longhorn.io/default-disks-config="$sylva_longhorn_disks" ; then
      echo "$(date -Iseconds) kubectl annotate ok"
    else
      echo "$(date -Iseconds) kubectl annotate nok, retrying..."
      sleep 2
      continue
    fi
    break
  else
    echo "$(date -Iseconds) failed to list nodes, retrying..."
    sleep 2
  fi
done
echo "successfully ensured Longhorn disks label and annotation"

{{- end -}}

{{/*

"in-resource-groups"

used to check if a "group" of resources is present in .Values.resource_groups

returns 'true' if the parameter is in .Values.resource_groups or if 'all' is in .Values.resource_groups
else returns ''

usage:

  {{ if (tuple . "baremetal-hosts" | include "in-resource-groups") }}
  ...


*/}}
{{- define "in-resource-groups" -}}
  {{- $envAll := index . 0 }}
  {{- $group := index . 1 }}
  {{- if $envAll.Values.resource_groups | has "all" -}}
  true
  {{- else if $envAll.Values.resource_groups | has $group -}}
  true
  {{- else -}}
  {{/* return an empty string, which will evaluate as false */}}
  {{- end -}}
{{- end -}}

{{/*

"quote-dict-values"

A Helm template function used to iterate over a dictionary and quote each of its values, before returning it.

usage:

  tuple .Values.kubelet_extra_args | include "quote-dict-values"

*/}}

{{- define "quote-dict-values" -}}
{{- $args := . | default dict -}}
{{- $quotedArgs := dict -}}
{{- range $key, $value := $args }}
  {{- if or (kindIs "float64" $value) (kindIs "int64" $value) (kindIs "bool" $value) }}
    {{- $quotedArgs = set $quotedArgs $key (quote $value) }}
  {{- else if kindIs "string" $value }}
    {{- $quotedArgs = set $quotedArgs $key $value }}
  {{- else if kindIs "slice" $value }}
    {{- $joinedList := join "," $value }}
    {{- $quotedArgs = set $quotedArgs $key $joinedList }}
  {{- else }}
    {{- fail (printf "Type '%s' of the value in key '%s' is not allowed" (typeOf $value) $key) }}
  {{- end }}
{{- end }}
{{- $quotedArgs | toYaml }}
{{- end }}

{{/* Function get-os-details prepares a structured representation of the OS details for label-node-with-os-info to consume for particular type of node like controlplane or machinedeployment.
This function returns a dictionary which contains os details in key/value pair*/}}
{{- define "get-os-details" -}}
  {{- $envAll := index . 0 -}}
  {{- $context := index . 1 -}} {{/* this is just used to display useful error messages */}}
  {{- $machine := index . 2 -}}
  {{- $def := (mergeOverwrite (deepCopy (index $envAll.Values $envAll.Values.capi_providers.infra_provider)) (deepCopy (index $machine $envAll.Values.capi_providers.infra_provider))) -}}
  {{- $image_key := tuple $def $envAll.Values $envAll.Values.os_images $context | include "compute-image-key" -}}
  {{- $details := dict "image" dict "extraArgs" (dict "node-labels" (printf "cluster=%s" $envAll.Values.name )) -}}
  {{- if and $image_key $def.image_name -}}
    {{- fail (printf "%s: both .image_key/.os_image_selector and .image_name are set or inherited, you need to use only one" $context) -}}
  {{- end -}}
  {{- if $image_key -}}
    {{- $os_image := $envAll.Values.os_images
                    | dig $image_key ""
                    | required (printf "%s: nothing in os_images for image key %s" $context $image_key) -}}
  {{- range $index,$item := list "os" "commit-tag" "os-release" "flavor" "filename" -}}
  {{- $val := $os_image | dig $item "" -}}
  {{- $_ := set $details.image $item $val -}}
  {{- $_ := set $details.extraArgs "node-labels" (printf "%s=%s,%s" $item $val (index $details.extraArgs "node-labels")) -}}
  {{- end -}}
  {{- $details | toYaml -}}
  {{- end -}}
{{- end -}}

{{/* Function label-node-with-os-info prepares kubectl label node command for each controlplane and different machine deployments taking care of the possiblity of
different OS might present on them. For example md0,md1 might have different OS installed so each correspdonding md's will have different tag, os_name, flavor  for installed OS so 
need to label the corresponding MD nodes accordingly*/}}
{{- define "label-node-with-os-info" -}}
{{- $envAll := index . 0 -}}
{{- $controlplane_def := index . 1 -}}
{{- $osdetail := include "get-os-details" (tuple $envAll ".<infra>/.control_plane.<infra>" $controlplane_def) | fromYaml -}}
{{/* Label the control plane node with os details installed in it and for which OS specific info is picked from the section controlplane defined with */}}
  {{- range $label,$val := $osdetail.image -}}
kubectl label node $(kubectl get nodes -o json | jq -r '.items[] | select((.metadata.labels."kubernetes.io/hostname"| split("-")[2] == "cp"))| .metadata.name') {{ $label }}={{ $val }}
  {{- printf "\n" -}}
  {{- end }}
{{/* Each machine deployment can have different OS installed so for that label each machine deployment 
with their corresponding OS details installed in it so for this details about OS is picked from the corresponding MD*/}}
kubectl wait --for=condition=Ready nodes --all --timeout=10m
{{- range $name,$spec := $envAll.Values.machine_deployments -}}
{{- $osdetail := include "get-os-details" (tuple $envAll (printf ".<infra>/.machine_deployment_default.<infra>/.machine_deployments.%s.<infra>" $spec.machinedeployment_name) $spec) | fromYaml -}}
  {{- range $label,$val := $osdetail.image -}}
kubectl label node $(kubectl get nodes -o json | jq -r '.items[] | select((.metadata.labels."kubernetes.io/hostname"| split("-")[2] == {{ $name }}))| .metadata.name') {{ $label }}={{ $val }}
  {{- printf "\n" -}}
  {{- end }}
{{- end }}
{{- end }}


{{/*
merge-append template: like mergeOverwrite, but append lists instead of overwriting them.

Usage:

    tuple $dst $src | include "merge-append"

Values:

    dest:
      one: thing
      two:
       - a
       - b

    source1:
      one: stuff
      two:
       - a
       - c

    source2:
      one: other
      two:
       - d

Template:

{{- tuple .Values.dest .Values.source1 .Values.source2 | include "merge-append" }}
{{ .Values.dest | toYaml }}

Result:

    one: other
    two:
    - a
    - b
    - a
    - c
    - d

*/}}
{{- define "merge-append" }}
    {{- $dst := first . }}
    {{- range $src := rest . }}
        {{- $dst := tuple $dst $src | include "_merge-append" }}
    {{- end }}
{{- end }}

{{- define "_merge-append" }}
    {{- $dst := index . 0 }}
    {{- $src := index . 1 }}
    {{- if not (kindIs "map" $src) }}
        {{- fail (printf "'merge-append' called with a source object which is not a map (<%s> is %s)" ($src | toString) (kindOf $src)) }}
    {{- end }}
    {{- if not (kindIs "map" $dst) }}
        {{- fail (printf "'merge-append' called with a source object which is not a map (<%s> is %s)" ($dst | toString) (kindOf $dst)) }}
    {{- end }}
    {{- $result := $dst }}
    {{- range $key,$value := $src }}
        {{- if (hasKey $dst $key) }}
            {{- if (eq (kindOf $value) (kindOf (get $dst $key))) }}
                {{- if (eq (kindOf $value) "slice") }}
                    {{- /* append src list to dst one */}}
                    {{- $_ := set $result $key (concat (get $dst $key) $value) }}
                {{- else if (eq (kindOf $value) "map") }}
                    {{- /* recurse in that case */}}
                    {{- $_ := tuple (get $dst $key) $value | include "merge-append" }}
                {{- else }}
                    {{- /* we can't merge other kind of values like string or integers, overwrite dst value with src one */}}
                    {{- /* NOTE: maybe we should have a merge-append and merge-overwrite-append to choose whether we should keep value from dst or not */}}
                    {{- $_ := set $result $key $value }}
                {{- end }}
            {{- else }}
                {{- /* we can't merge two different kind of values, overwrite dst value with src one */}}
                {{- /* NOTE: maybe we should have a must-merge-append variant that would fail in that case? of fail inconditionally? */}}
                {{-  if (eq (kindOf $value) "map") }}
                    {{- /* deepCopy maps, otherwise they would be passed by reference and source could be updated by subsequent merges */}}
                    {{- $_ := set $result $key (deepCopy $value) }}
                {{- else }}
                    {{- $_ := set $result $key $value }}
                {{- end }}
            {{- end }}
        {{- else }}
            {{- /* key not in dst, merge it from src */}}
            {{-  if (eq (kindOf $value) "map") }}
                {{- /* deepCopy maps, otherwise they would be passed by reference and source could be updated by subsequent merges */}}
                {{- $_ := set $result $key (deepCopy $value) }}
            {{- else }}
                {{- $_ := set $result $key $value }}
            {{- end }}
        {{- end }}
    {{- end }}
    {{- $dst := $result }}
{{- end }}


{{/*
power-merge template: like mergeOverwrite, but use a DSL on source to decide how each property is merged.


(delete) to delete a property

    dst:
      one: thing
      two: stuff

    src:
      (delete)one: null
      two: stuff

    result:
      two: stuff


(append) to append a value to an array

    dst:
      one:
        - thing

    src:
      (append)one:
        - stuff

    result:
      one:
        - thing
        - stuff


(prepend) to prepend a value to an array

    dst:
      one:
        - thing

    src:
      (prepend)one:
        - stuff

    result:
      one:
        - stuff
        - thing


Usage:

    tuple $dst $src | include "power-merge"

Values:

    dest:
      one: thing
      two:
       - a
       - b

    source1:
      one: stuff
      (append)two:
       - a
       - c

    source2:
      one: other
      (prepend)two:
       - d

Template:

{{- tuple .Values.dest .Values.source1 .Values.source2 | include "power-merge" }}
{{ .Values.dest | toYaml }}

Result:

    one: other
    two:
    - d
    - a
    - b
    - a
    - c

*/}}
{{- define "power-merge" }}
    {{- $dst := first . }}
    {{- range $src := rest . }}
        {{- $dst := tuple $dst $src | include "_power-merge" }}
    {{- end }}
{{- end }}

{{- define "_power-merge" }}
    {{- $dst := index . 0 }}
    {{- $src := index . 1 }}
    {{- if not (kindIs "map" $src) }}
        {{- fail (printf "'power-merge' called with a source object which is not a map (<%s> is %s)" ($src | toString) (kindOf $src)) }}
    {{- end }}
    {{- if not (kindIs "map" $dst) }}
        {{- fail (printf "'power-merge' called with a source object which is not a map (<%s> is %s)" ($dst | toString) (kindOf $dst)) }}
    {{- end }}
    {{- $result := $dst }}
    {{- range $key,$value := $src }}

        {{- /* get the opperation to apply from prefix of the key : (append)foo or (prepend)bar */}}
        {{- $opp := "overwrite" -}}
        {{- if (hasPrefix "(default)" $key) -}}
            {{- $key = trimPrefix "(default)" $key -}}
            {{- $opp = "default" -}}
        {{- else if (hasPrefix "(append)" $key) -}}
            {{- $key = trimPrefix "(append)" $key -}}
            {{- $opp = "append" -}}
        {{- else if (hasPrefix "(prepend)" $key) -}}
            {{- $key = trimPrefix "(prepend)" $key -}}
            {{- $opp = "prepend" -}}
        {{- else if (hasPrefix "(delete)" $key) -}}
            {{- $key = trimPrefix "(delete)" $key -}}
            {{- $opp = "delete" -}}
        {{- end -}}

        {{- if (eq $opp "delete") -}}
            {{- /* remove the key from the result if src has (delete) instruction */}}
            {{- $_ := unset $result $key -}}
        {{- else if (hasKey $dst $key) }}
            {{- /* revert dst and src values for key to make src the default */}}
            {{- if (eq $opp "default") -}}
              {{- $val := get $dst $key -}}
              {{- $_ := set $result $key $value -}}
              {{- $value = $val -}}
            {{- end -}}

            {{- if (eq (kindOf $value) (kindOf (get $dst $key))) }}
                {{- if (eq (kindOf $value) "slice") }}

                    {{- if (eq $opp "append") -}}
                        {{- $_ := set $result $key (concat (get $dst $key) $value) }}
                    {{- else if (eq $opp "prepend") -}}
                        {{- $_ := set $result $key (concat $value (get $dst $key)) }}
                    {{- else -}}
                        {{- $_ := set $result $key $value }}
                    {{- end -}}

                {{- else if (eq (kindOf $value) "map") }}
                    {{- /* recurse in that case */}}
                    {{- $_ := tuple (get $dst $key) $value | include "power-merge" }}
                {{- else }}
                    {{- /* we can't merge other kind of values like string or integers, overwrite dst value with src one */}}
                    {{- /* NOTE: maybe we should have a power-merge and power-merge-overwrite to choose whether we should keep value from dst or not */}}
                    {{- $_ := set $result $key $value }}
                {{- end }}
            {{- else }}
                {{- /* we can't merge two different kind of values, overwrite dst value with src one */}}
                {{- /* NOTE: maybe we should have a must-power-merge variant that would fail in that case? of fail inconditionally? */}}
                {{-  if (eq (kindOf $value) "map") }}
                    {{- /* power-merge maps to avoid keeping opperations from keys */}}
                    {{- $_ := set $result $key dict }}
                    {{- $_ := tuple (get $result $key) $value | include "power-merge" }}
                {{- else }}
                    {{- $_ := set $result $key $value }}
                {{- end }}
            {{- end }}
        {{- else }}
            {{- /* key not in dst, merge it from src */}}
            {{-  if (eq (kindOf $value) "map") }}
                {{- /* power-merge maps to avoid keeping opperations from keys */}}
                {{- $_ := set $result $key dict }}
                {{- $_ := tuple (get $result $key) $value | include "power-merge" }}
            {{- else }}
                {{- $_ := set $result $key $value }}
            {{- end }}
        {{- end }}
    {{- end }}
    {{- $dst := $result }}
{{- end -}}

{{/*
safe-include template: fail if the result of a provided named template is an Error dictionary. Else return the result

Usage:

    tuple $template $arg0 ... $argN | include "safe-include"

*/}}
{{- define "safe-include" }}
    {{- $template := index . 0 }}
    {{- $args := slice . 1 }}

    {{- $result := include $template $args | fromYaml -}}

    {{- if hasKey $result "Error" -}}
        {{- fail (printf "The named template '%s' failed with error: %s" $template (get $result "Error")) }}
    {{- end }}

    {{- $result | toYaml -}}
{{- end }}
