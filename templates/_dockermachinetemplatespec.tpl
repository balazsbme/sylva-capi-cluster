{{ define "DockerMachineTemplateSpec" }}
customImage: {{ .Values.image }}
extraMounts:
  - containerPath: /var/run/docker.sock
    hostPath: /var/run/docker.sock
{{ end }}