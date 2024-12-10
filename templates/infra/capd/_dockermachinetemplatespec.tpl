{{- define "DockerMachineTemplateResource-hook" }}
  {{- $envAll := index . 0 -}}
  {{- $def := index . 1 -}}

metadata:
  labels: null
spec:
  template:
    spec:
      {{- if or $envAll.Values.capd.image_name $envAll.Values.control_plane.capd.image_name }}
      customImage: {{ pluck "image_name" $envAll.Values.capd ($envAll.Values.control_plane.capd | default dict) | last }}
      {{- end }}
      {{- if $envAll.Values.capd.docker_host_socket }}
      extraMounts:
        - containerPath: {{ $envAll.Values.capd.docker_host_socket }}
          hostPath: {{ $envAll.Values.capd.docker_host_socket }}
      {{- end }}
{{- end }}
