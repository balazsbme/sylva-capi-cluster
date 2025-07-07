{{- define "OpenshiftAssistedControlPlane-resource-overlay" -}}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

  {{- $hasRegistryMirrors := and $envAll.Values.registry_mirrors (not (empty $envAll.Values.registry_mirrors.hosts_config)) }}

spec:
  replicas: {{ $control_plane_def.control_plane_replicas }}
  distributionVersion: {{ $envAll.Values.openshift.version }}
  machineTemplate:
    infrastructureRef:
      namespace: {{ $envAll.Release.Namespace }}
      apiVersion: {{ include "getApiVersion" $control_plane_def.machinetemplate_resource_kind }}
      kind: {{ $control_plane_def.machinetemplate_resource_kind }}
      name: {{ $control_plane_def.machinetemplate_resource_name }}
  openshiftAssistedConfigSpec:
    {{- /* openshiftAssistedConfigSpec have an additionalNTPSources, so set the second arg to true */}}
    {{ tuple $envAll true | include "openshiftCommonBootstrapSpec" | nindent 4 }}
    nmStateConfigLabelSelector:
      matchLabels:
        sylva.org/nmstate: {{ $envAll.Values.name }}-control-plane
  config:
    {{- /* config does not need additionalNTPSources */}}
    {{ tuple $envAll false | include "openshiftCommonBootstrapSpec" | nindent 4 }}
    {{- if $hasRegistryMirrors }}
    imageRegistryRef:
      name: {{ $envAll.Values.name }}-mirror-registry-config
    {{- end }}
    {{- if dig "baseDomain" "" $envAll.Values.openshift | eq "" }}
      {{- fail (printf "openshift cluster requires openshift.baseDomain") }}
    {{- end }}
    baseDomain: {{ $envAll.Values.openshift.baseDomain }}
    {{- /* cabpoa set baselineCapabilitySet to None; additionalEnabledCapabilities can be customized */}}
    {{- if $envAll.Values.openshift.additionalEnabledCapabilities }}
    capabilities:
      additionalEnabledCapabilities:
        {{- range $envAll.Values.openshift.additionalEnabledCapabilities }}
        - {{ . }}
        {{- end }}
    {{- end }}
    {{- /* only multiple node will have a VIP, single node does not have VIP */}}
    {{- if gt (len $envAll.Values.baremetal_hosts) 1 }}
    # OpenShift need two VIPs, for kube api only on control nodes; one for workload services, on ALL nodes
    # cluster_virtual_ip is used for apiVIP; openshift.ingressVIP is used for ingressVIP
    apiVIPs:
      - {{ $envAll.Values.cluster_virtual_ip }}
    {{- if dig "ingressVIP" "" $envAll.Values.openshift | eq "" }}
      {{- fail (printf "openshift multi-node cluster requires openshift.ingressVIP") }}
    {{- end }}
    ingressVIPs:
      - {{ $envAll.Values.openshift.ingressVIP }}
    {{- end }}
{{- end }}

{{- define "capm3-cabpoa-controlplane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  spec:
    openshiftAssistedConfigSpec:
      nodeRegistration:
        kubeletExtraLabels:
        - 'metal3.io/uuid="${METADATA_UUID}"'
{{- end }}

{{- define "capm3-cabpoa-configtemplate-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}
  spec:
    template:
      spec:
        nodeRegistration:
          kubeletExtraLabels:
          - 'metal3.io/uuid="${METADATA_UUID}"'
{{- end }}
