---
apiVersion: v1
kind: Namespace
metadata:
  name: metallb-system
  labels:
    pod-security.kubernetes.io/enforce: privileged
    pod-security.kubernetes.io/audit: privileged
    pod-security.kubernetes.io/warn: privileged
---
apiVersion: helm.cattle.io/v1
kind: HelmChart
metadata:
  name: metallb
  namespace: metallb-system
spec:
  bootstrap: true
  chart: {{ .Values.helm_oci_url.metallb | default "metallb" }}
  repo: {{ empty .Values.helm_oci_url.metallb | ternary "https://metallb.github.io/metallb" "" }}
  version: {{ .Values.helm_versions.metallb }}
  targetNamespace: metallb-system
  {{- if (or .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.metallb)  }}
  repoCA: |- {{ empty .Values.helm_extra_ca_certs.metallb | ternary .Values.helm_extra_ca_certs.default .Values.helm_extra_ca_certs.metallb | nindent 10 }}
  {{- end }}
  valuesContent: |- {{ .Values.metallb_helm_values | toYaml | nindent 4 }}
