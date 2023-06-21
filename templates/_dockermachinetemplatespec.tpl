{{- define "DockerMachineTemplateSpec" }}
{{- if .Values.image }}
customImage: {{ .Values.image }}
{{- end }}
{{- if .Values.capd.docker_host_socket }}
extraMounts:
  - containerPath: {{ .Values.capd.docker_host_socket }}
    hostPath: {{ .Values.capd.docker_host_socket }}
{{- end }}
{{- end }}
