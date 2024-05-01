{{ define "AWSManagedControlPlaneSpec" }}
{{- $envAll := index . 0 -}}
region: {{ .Values.capa.region }}
sshKeyName: {{ .Values.capa.sshKeyName }}
version: {{ $envAll.Values.capa.version }}
associateOIDCProvider: {{ .Values.capa.associateOIDCProvider }}
addons:
{{- toYaml .Values.capa.addons | nindent 2 }}
network:
  vpc:
    cidrBlock: {{ .Values.capa.network.vpc.cidrBlock }}
    availabilityZoneSelection: {{ .Values.capa.network.vpc.availabilityZoneSelection }}
  subnets:
{{- toYaml .Values.capa.network.subnets | nindent 4 }}
eksClusterName: {{ .Values.name }}
endpointAccess:
  public: {{ .Values.capa.endpointAccess.public }}
  private: {{ .Values.capa.endpointAccess.private }}
logging:
  apiServer: {{ .Values.capa.logging.apiServer }}
  authenticator: {{ .Values.capa.logging.authenticator }}
  scheduler: {{ .Values.capa.logging.scheduler }}
  controllerManager: {{ .Values.capa.logging.controllerManager }}
{{ end }}