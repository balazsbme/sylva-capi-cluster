{{- define "baremetal-hosts" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

  {{- $no_longhorn_disk_bmh_list := list -}}
  {{- $bmc_addresses := dict -}}
  {{- range $bmh_name, $bmh_data := $envAll.Values.baremetal_hosts }}

    {{/*********** Finalize the definition of the baremetal_host.X
    item by merging the baremetal_host_default */}}
    {{- $bmh_def := dict -}}
    {{- $bmh_def := deepCopy ($envAll.Values.baremetal_host_default | default dict) -}}
    {{- $bmh_def := mergeOverwrite $bmh_def $bmh_data -}}

    {{/*********** Validate unique BMC addresses */}}
    {{- $bmc_address := dig "bmh_spec" "bmc" "address" "" $bmh_def -}}
    {{- if $bmc_address -}}
      {{- if hasKey $bmc_addresses $bmc_address -}}
        {{- fail (printf "Duplicate BMC address '%s' found. Each BMC address must be unique across all baremetal hosts." $bmc_address) -}}
      {{- else -}}
        {{- $_ := set $bmc_addresses $bmc_address $bmh_name -}}
      {{- end -}}
    {{- end -}}

    {{/*********** Prepare complete labels used in generated object */}}
    {{- $labels := dict -}}
    {{- $labels := deepCopy ($bmh_def | dig "bmh_metadata" "labels" dict) -}}
    {{- $_ := mergeOverwrite $labels (include "sylva-capi-cluster.labels" $envAll | fromYaml) -}}

    {{/*********** Prepare interface mapping annotation */}}
    {{- $interface_mappings := deepCopy ($bmh_def.interface_mappings | default dict) -}}
    {{- tuple $envAll $interface_mappings | include "add-bmh-default-interface-mappings" -}}
    {{- $nic_annotations := dict -}}
    {{- range $nic_name, $nic_mapping := $interface_mappings }}
        {{- if (hasKey $nic_mapping "mac_address") -}}
          {{- $_ := set $nic_annotations (printf "interface-mac.sylva.org/%s" $nic_name) $nic_mapping.mac_address -}}
        {{- else if (hasKey $nic_mapping "inspection_name") -}}
          {{- $_ := set $nic_annotations (printf "interface-name.sylva.org/%s" $nic_name) $nic_mapping.inspection_name -}}
        {{- end -}} {{/* Schema will ensure that we've oneOf them */}}
    {{- end -}}

    {{/*********** Prepare complete annotations used in generated object */}}
    {{- $annotations := mergeOverwrite (deepCopy $nic_annotations) (deepCopy ($bmh_def | dig "bmh_metadata" "annotations" dict)) -}}
    {{- $_ := set $annotations "sylvaproject.org/baremetal-host-name" $bmh_name -}}
    {{- $_ := set $annotations "sylvaproject.org/cluster-name" $envAll.Values.name -}}
    {{- if (hasKey $annotations "disk") -}}
      {{- fail (printf "baremetal_hosts.%s.bmh_metadata.annotations.disk is not accepted, as the Longhorn defaultDataPath configuration is now obsolete. Please use '(baremetal_host_default|baremetal_hosts.x).longhorn_disk_config' for specifying Longhorn disks config" $bmh_name) -}}
    {{- end -}}

    {{/*********** Check if the required annotations are set when snmp is enabled */}}
    {{- if (eq (get $labels "snmp-enabled") "true") -}}
    {{- $_ := required (printf "(baremetal_hosts.%s|baremetal_hosts_default).bmh_metadata.annotations.sylvaproject.org/snmp-auth must be set since snmp-enabled is true" $bmh_name) (get $annotations "sylvaproject.org/snmp-auth") -}}
    {{- $_ := required (printf "(baremetal_hosts.%s|baremetal_hosts_default).bmh_metadata.annotations.sylvaproject.org/snmp-hw-type must be set since snmp-enabled is true" $bmh_name) (get $annotations "sylvaproject.org/snmp-hw-type") -}}
    {{- $_ := required (printf "(baremetal_hosts.%s|baremetal_hosts_default).bmh_metadata.annotations.sylvaproject.org/snmp-endpoint must be set since snmp-enabled is true" $bmh_name) (get $annotations "sylvaproject.org/snmp-endpoint") -}}
    {{- end -}}

    {{/*********** set the Base64 BMH annotation key "sylvaproject.org/default-longhorn-disks-config" value */}}
    {{- $sylva_longhorn_annotation := get $annotations "sylvaproject.org/default-longhorn-disks-config" -}}
    {{- $sylva_longhorn_disk_config := get $bmh_def "longhorn_disk_config" -}}

    {{- if $sylva_longhorn_annotation }}
      {{- fail "longhorn annotations 'bmh_metadata.annotations.sylvaproject.org/default-longhorn-disks-config' defined are obsolete and no more supported starting from 1.4.x versions. Please refer to the Sylva Longhorn documentation to define the 'baremetal_hosts.xxx.longhorn_disk_config' instead." -}}
    {{- end }}

    {{- if $envAll.Values.enable_longhorn }}
      {{- if $sylva_longhorn_disk_config -}}
        {{- $_ := set $annotations "sylvaproject.org/default-longhorn-disks-config" ($sylva_longhorn_disk_config | toJson | b64enc) -}}
      {{- else -}}
        {{/* we add empty longhorn annotation value for the BMH missing it, so that:
          - the Metal3DataTemplate.spec.metaData.fromAnnotations that looks up this annotation key is able to find it
          - the shell-longhorn-mounts named template (in templates/_helpers.tpl) does not do anything */}}
        {{- $_ := set $annotations "sylvaproject.org/default-longhorn-disks-config" ("" | b64enc) -}}
        {{- $no_longhorn_disk_bmh_list = append $no_longhorn_disk_bmh_list $bmh_name -}}
      {{- end -}}
    {{- end }}

    {{/*********** Check presence of baremetal_hosts credentials */}}
    {{- $bmh_credentials := $bmh_def.credentials | required (printf ".credentials needs to be specified at baremetal_hosts.%s.credentials" $bmh_name) }}
    {{- $bmh_spec := $bmh_def.bmh_spec }}
    {{- $_ := dict "bmc" (dict "credentialsName" (printf "%s-%s-secret" $envAll.Values.name $bmh_name)) | mergeOverwrite $bmh_spec }}

    {{/*********** Validate only a single gateway is defined */}}
    {{- $matching_machine_group_values := include "getMatchingValuesDefinitionForBmh" (tuple $envAll $bmh_name $bmh_def) | fromJson }}
    {{- tuple $matching_machine_group_values $bmh_name | include "validate-gateway" -}}

    {{- if and (hasKey $bmh_data "ip_preallocations") (ne (dig "ip_preallocations" "primary" "" $bmh_data) "") }}
      {{- $_ := set $bmh_spec "preprovisioningNetworkDataName" (print $bmh_name "-preprovisioning-netdata") }}
      {{- $preprovisioningNetworkData := include "translateNetworkConfigToNmstate" (tuple $matching_machine_group_values $bmh_name $bmh_def $envAll.Values.capm3 $envAll.Values.capi_providers.bootstrap_provider) }}

    {{/*********** Create related hostfirmwaresettings for the target bmh */}}
    {{- $hfs_settings := dict -}}
    {{- if $envAll.Values.default_boot_mode | contains "UEFI" }}
      {{- $_ := set $hfs_settings "BootMode" "Uefi" }}
    {{- else }}
      {{- $_ := set $hfs_settings "BootMode" "Bios" }}
    {{- end }}

---
apiVersion: v1
kind: Secret
metadata:
  name: {{ $bmh_name }}-preprovisioning-netdata
  namespace: {{ $envAll.Release.Namespace }}
  annotations:
    helm.sh/resource-policy: keep  # this secret should not be deleted before bmh
    sylva-capi-cluster/matching-machine-group: {{ $matching_machine_group_values.machineGroupName }}
{{- if $nic_annotations -}}
  {{- $nic_annotations | default | toYaml | nindent 4 -}}
{{- end }}
type: Opaque
stringData:
  {{- if $envAll.Values.generateUnitTestData }}
  networkData: {{ $preprovisioningNetworkData | nindent 4 }}
  {{- else }}
  networkData: | {{ $preprovisioningNetworkData | nindent 4 }}
  {{- end }}
{{- if eq $envAll.Values.capi_providers.bootstrap_provider "cabpoa" }}
  {{- $NMStateConfigInterfaces := include "getNMstateConfigInterfaces" (tuple $matching_machine_group_values $bmh_name $bmh_def $envAll.Values.capm3) }}
---
apiVersion: agent-install.openshift.io/v1beta1
kind: NMStateConfig
metadata:
  name: {{ printf "%s-%s-nmstate" $envAll.Values.name  $bmh_name }}
  labels:
    sylva.org/nmstate: {{ printf "%s-%s" $envAll.Values.name $matching_machine_group_values.machineGroupName }}
spec:
  config: {{ $preprovisioningNetworkData | nindent 4 }}
  interfaces: {{ $NMStateConfigInterfaces | nindent 4 }}
{{- end }}
{{- end }}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ printf "%s-%s" $envAll.Values.name $bmh_name }}-secret
  namespace: {{ $envAll.Release.Namespace }}
  annotations:
    helm.toolkit.fluxcd.io/driftDetection: disabled
type: Opaque
stringData:
  username: {{ $bmh_credentials.username | quote }}
  password: {{ $bmh_credentials.password | quote }}


---
apiVersion: metal3.io/v1alpha1
kind: HostUpdatePolicy
metadata:
  name: {{ printf "%s-%s" $envAll.Values.name $bmh_name }}
  namespace: {{ $envAll.Release.Namespace }}
spec:
  firmwareSettings: onReboot
---
apiVersion: metal3.io/v1alpha1
kind: HostFirmwareSettings
metadata:
  name: {{ printf "%s-%s" $envAll.Values.name $bmh_name }}
  namespace: {{ $envAll.Release.Namespace }}
  annotations:
    helm.toolkit.fluxcd.io/driftDetection: disabled
spec:
  settings:
{{- if $envAll.Values.default_boot_mode | contains "UEFI" }}
    BootMode: Uefi
{{- else }}
    BootMode: Bios
{{- end }}
{{- if $envAll.Values.default_boot_mode | contains "SecureBoot" }}
    SecureBoot: Enabled
{{- else }}
    SecureBoot: Disabled
{{- end }}
---
apiVersion: metal3.io/v1alpha1
kind: BareMetalHost
metadata:
  name: {{ printf "%s-%s" $envAll.Values.name $bmh_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
{{ $labels | toYaml | indent 4 }}
  annotations:
{{ $annotations | toYaml | indent 4 }}
spec: {{ $bmh_spec | toYaml | nindent 2 }}
{{- end }}

{{/*********** Having added each BMH having no Longhorn disk specification in a list, check it not as long as list of BMHs, if 'enable_longhorn: true' */}}
{{- if and $envAll.Values.enable_longhorn (eq (len $no_longhorn_disk_bmh_list) (len $envAll.Values.baremetal_hosts)) -}}
  {{- fail "'enable_longhorn: true' is used, but none of the baremetal_host_default or baremetal_hosts entries is configured with 'longhorn_disk_config' for specifying Longhorn disks config. Please refer to Sylva Longhorn documentation" -}}
{{- end -}}

{{- end }}
