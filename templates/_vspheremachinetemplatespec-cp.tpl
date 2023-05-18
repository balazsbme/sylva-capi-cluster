{{ define "VSphereMachineTemplateSpec-CP" }}
cloneMode: linkedClone
datacenter: {{ .Values.capv.dataCenter }} 
datastore: {{ .Values.capv.dataStore }}
diskGiB: 25
folder: {{ .Values.capv.folder }}
memoryMiB: 8192
network:
  devices:
  - dhcp4: true
    networkName: {{ .Values.capv.network }}
numCPUs: 2
resourcePool: {{ .Values.capv.resourcePool }}
server: {{ .Values.capv.server }}
storagePolicyName: {{ .Values.capv.storagePolicyName }}
template: {{ .Values.image }}
thumbprint: {{ .Values.capv.tlsThumbprint }}
{{ end }}
