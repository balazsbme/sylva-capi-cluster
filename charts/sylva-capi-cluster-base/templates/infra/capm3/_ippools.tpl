{{- define "ippool" -}}
  {{- $envAll := index . 0 -}}
  {{- $network_name := index . 1 -}}
  {{- $network_def := index . 2 -}}

---
# NOTE: API explained at https://github.com/metal3-io/ip-address-manager/blob/main/docs/api.md#ippool
apiVersion: {{ include "getApiVersion" "IPPool" }}
kind: IPPool
metadata:
  name: {{ printf "%s-%s-pool" $envAll.Values.name $network_name }}
  namespace: {{ $envAll.Release.Namespace }}
spec:
  clusterName: {{ $envAll.Values.name }}
{{/* namePPrefix was partially hardcoded until now, so we need to keep the same values for backward compatibility and upgrades since this field is immutable */}}
  {{- $prefix := "" }}
  {{- if eq $network_name "primary" }}
    {{- $prefix = "bmv4" }}
  {{- else if eq $network_name "provisioning" }}
    {{- $prefix = "prov" }}
  {{- else }}
    {{- $prefix = $network_name }}
  {{- end }}
  namePrefix: {{ $envAll.Values.name }}-{{ $prefix }}
  {{- if $network_def.gateway }}
  gateway: {{ $network_def.gateway }}
  {{- end }}
  pools:
  - start: {{ $network_def.start }}
    end: {{ $network_def.end }}
  prefix: {{ regexSplit "/" $network_def.subnet -1 | last }}
  {{- $startIP := split "." $network_def.start }}
  {{- $endIP := split "." $network_def.end }}
  {{- $preAllocationsExist := false }}
  {{- range $bmh_name, $_ := $envAll.Values.baremetal_hosts }}
    {{- with index $envAll.Values.baremetal_hosts $bmh_name "ip_preallocations" }}
      {{- if hasKey . $network_name }}
        {{- $ip := index . $network_name }}
        {{- $checkIP := split "." $ip }}
        {{- if and (eq $startIP._0 $checkIP._0) (eq $startIP._1 $checkIP._1) (eq $startIP._2 $checkIP._2) (and (ge (int $checkIP._3) (int $startIP._3)) (le (int $checkIP._3) (int $endIP._3))) }}
          {{- if not $preAllocationsExist }}
  preAllocations:
            {{- $preAllocationsExist = true }}
          {{- end }}
    {{ printf "%s-%s-%s-%s-pool" $envAll.Values.name $bmh_name $envAll.Values.name $network_name }}: {{ $ip }}
        {{ else }}
          {{ printf "[ERROR] Pre-allocated IP %s is not inside the '%s' network allocation range %s-%s " $ip $network_name $network_def.start $network_def.end | fail }}
        {{- end }}
      {{- end }}
    {{- end }}
  {{- end }}
{{ end }}
