{{ define "VSphereMachineTemplateSpec-CP" }}
cloneMode: linkedClone
datacenter: {{ .Values.capv.dataCenter }}
{{- if ne .Values.capv.dataStore "replace_me" }}
datastore: {{ .Values.capv.dataStore }}
{{- end }}
diskGiB: {{ .Values.capv.diskGiB }}
folder: {{ .Values.capv.folder }}
memoryMiB: {{ .Values.capv.memoryMiB }}
network:
  devices:
  - dhcp4: true
    networkName: {{ .Values.capv.network }}
numCPUs: {{ .Values.capv.numCPUs }}
resourcePool: {{ .Values.capv.resourcePool }}
server: {{ .Values.capv.server }}
{{- if ne .Values.capv.storagePolicyName "replace_me" }}
storagePolicyName: {{ .Values.capv.storagePolicyName }}
{{- end }}
template: {{ .Values.image }}
thumbprint: {{ .Values.capv.tlsThumbprint }}
{{ end }}
