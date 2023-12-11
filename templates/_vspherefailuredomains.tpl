{{ define "VSphereFailureDomains" }}
{{- $envAll := index . 0 -}}
{{ range $failure_domain_name, $failure_domain_spec := $envAll.Values.capv.failureDomains }}
apiVersion: {{ $envAll.Values.apiVersions.VSphereFailureDomain }}
kind: VSphereFailureDomain
metadata:
  name: {{ $failure_domain_name }}
  namespace: {{ $envAll.Release.Namespace }}
  labels:
    name: {{ $failure_domain_name }}
spec:
  region:
    name: {{ $failure_domain_spec.region.name }}
    type: {{ $failure_domain_spec.region.type }}
    tagCategory: {{ $failure_domain_spec.region.tagCategory }}
  zone:
    name: {{ $failure_domain_spec.zone.name }}
    type: {{ $failure_domain_spec.zone.type }}
    tagCategory: {{ $failure_domain_spec.zone.tagCategory }}
  topology:
    datacenter: {{ $failure_domain_spec.topology.datacenter }}
{{- if $failure_domain_spec.topology.computeCluster }}
    computeCluster: {{ $failure_domain_spec.topology.computeCluster }}
{{- end }}
    hosts:
{{- if $failure_domain_spec.topology.hosts }}
{{- if $failure_domain_spec.topology.hosts.vmGroupName }}
      vmGroupName: {{ $failure_domain_spec.topology.hosts.vmGroupName }}
{{- end }}
{{- if $failure_domain_spec.topology.hosts.hostGroupName }}
      hostGroupName: {{ $failure_domain_spec.topology.hosts.hostGroupName }}
{{- end }}
{{- end }}
    networks:
      {{ $failure_domain_spec.topology.networks | toYaml }}
{{- if $failure_domain_spec.topology.datastore }}
    datastore: {{ $failure_domain_spec.topology.datastore }}
{{- end }}
---
{{ $deployment_zone_spec := $failure_domain_spec.deploymentZone }}
apiVersion: {{ $envAll.Values.apiVersions.VSphereDeploymentZone }}
kind: VSphereDeploymentZone
metadata:
  name: {{ $failure_domain_name }}
  namespace: {{ $envAll.Release.Namespace }}
spec:
  server: {{ $deployment_zone_spec.server }}
  failureDomain: {{ $failure_domain_name }}
  controlPlane: {{ $deployment_zone_spec.controlPlaneSuitable }}
  placementConstraint:
{{- if $deployment_zone_spec.placementConstraint }}
{{- if $deployment_zone_spec.placementConstraint.resourcePool }}
    resourcePool: {{ $deployment_zone_spec.placementConstraint.resourcePool }}
{{- end }}
{{- if $deployment_zone_spec.placementConstraint.folder }}
    folder: {{ $deployment_zone_spec.placementConstraint.folder }}
{{- end }}
{{- end }}
---
{{ end }}
{{ end }}
