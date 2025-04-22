{{ define "VSphereMachineTemplate-resource-CP-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  template:
    spec:
      cloneMode: {{ $envAll.Values.capv.template_clone_mode }}
      datacenter: {{ $envAll.Values.capv.dataCenter | quote }}
      {{- if $envAll.Values.capv.dataStore }}
      datastore: {{ $envAll.Values.capv.dataStore }}
      {{- end }}
      diskGiB: {{ pluck "diskGiB" $envAll.Values.capv ($control_plane_def.capv | default dict) | last | required "'diskGiB' needs to be defined under capv or control_plane.capv" }}
      folder: {{ $envAll.Values.capv.folder }}
      memoryMiB: {{ pluck "memoryMiB" $envAll.Values.capv ($control_plane_def.capv | default dict) | last | required "'memoryMiB' needs to be defined under capv or control_plane.capv" }}
      network:
        devices:
        {{- range $network_key, $network_def := $envAll.Values.capv.networks }}
          - dhcp4: {{ $network_def.dhcp4 | default false }}
            networkName: {{ $network_def.networkName }}
        {{- end }}
      numCPUs: {{ pluck "numCPUs" $envAll.Values.capv ($control_plane_def.capv | default dict) | last | required "'numCPUs' needs to be defined under capv or control_plane.capv" }}
      resourcePool: {{ $envAll.Values.capv.resourcePool }}
      server: {{ $envAll.Values.capv.server }}
      {{- if $envAll.Values.capv.storagePolicyName }}
      storagePolicyName: {{ $envAll.Values.capv.storagePolicyName }}
      {{- end }}
      template: {{ pluck "image_name" $envAll.Values.capv $control_plane_def.capv | last | required "'image_name' needs to be defined under capv or control_plane.capv" }}
      thumbprint: {{ $envAll.Values.capv.tlsThumbprint }}
{{ end }}
