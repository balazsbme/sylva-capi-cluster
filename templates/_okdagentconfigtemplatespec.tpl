{{- define "AgentBootstrapConfigTemplateSpec" -}}
{{- $envAll := index . 0 -}}

{{- $useProxy := and $envAll.Values.proxies (not (empty $envAll.Values.proxies.http_proxy)) }}
{{- $addNTP := and $envAll.Values.ntp (not (empty $envAll.Values.ntp.servers)) }}

{{- /* Pick the last machine deployment group that has non zero replica */}}
{{- $worker_machine_group := "" }}
{{- range $md_name, $md_values := $envAll.Values.machine_deployments }}
  {{- if (dig "replicas" 0 $md_values) }}
    {{- $worker_machine_group = $md_name }}
  {{- end }}
{{- end }}

{{- if eq $worker_machine_group "" }}
  {{ printf "[ERROR] None of the machine deployment group has non-zero replicas" | fail }}
{{- end -}}

nmStateConfigLabelSelector:
  matchLabels:
    sylva.org/nmstate: {{ printf "%s-%s" $envAll.Values.name $worker_machine_group }}
pullSecretRef:
  name: "pull-secret"
sshAuthorizedKey: {{ $envAll.Values.okd.sshAuthorizedKey }}
{{- if $useProxy }}
proxy:
  httpProxy: "{{ $envAll.Values.proxies.http_proxy }}"
  httpsProxy: "{{ $envAll.Values.proxies.http_proxy }}"
  noProxy: "{{ $envAll.Values.proxies.no_proxy }}"
{{- end }}
{{- if $addNTP }}
additionalNTPSources:
  {{- range  $envAll.Values.ntp.servers }}
  - {{ . | quote }}
  {{- end }}
{{- end }}

{{- end }}
