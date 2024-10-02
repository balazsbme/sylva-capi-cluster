{{- define "openshiftCommonBootstrapSpec" }}
  {{- $envAll := index . 0 -}}
  {{- $useProxy := and $envAll.Values.proxies (not (empty $envAll.Values.proxies.http_proxy)) }}
  {{- $addNTP := and $envAll.Values.ntp (not (empty $envAll.Values.ntp.servers)) }}
pullSecretRef:
  name: "pull-secret"
sshAuthorizedKey: {{ $envAll.Values.openshift.sshAuthorizedKey }}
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
