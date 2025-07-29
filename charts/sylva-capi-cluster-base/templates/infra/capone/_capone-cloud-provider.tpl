{{- define "capone-cloud-provider-manifest" -}}
---
apiVersion: v1
kind: Secret
metadata:
  name: cloud-config
  namespace: kube-system
stringData:
  config.yaml: |
    opennebula:
      endpoint:
        ONE_XMLRPC: {{ .Values.capone.ONE_XMLRPC }}
        ONE_AUTH: {{ .Values.capone.ONE_AUTH }}
      publicNetwork:
        name: {{ .Values.capone.public_network }}
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: opennebula-cloud-controller-manager
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: system:opennebula-cloud-controller-manager
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
  - kind: ServiceAccount
    name: opennebula-cloud-controller-manager
    namespace: kube-system
---
apiVersion: apps/v1
kind: DaemonSet
metadata:
  labels:
    k8s-app: cloud-controller-manager
  name: cloud-controller-manager
  namespace: kube-system
spec:
  selector:
    matchLabels:
      k8s-app: cloud-controller-manager
  template:
    metadata:
      labels:
        k8s-app: cloud-controller-manager
    spec:
      serviceAccountName: opennebula-cloud-controller-manager
      containers:
        - name: cloud-controller-manager
          image: "ghcr.io/opennebula/cloud-provider-opennebula:latest"
          imagePullPolicy: IfNotPresent
          command:
            - /opennebula-cloud-controller-manager
            - --cloud-provider=opennebula
            - --cluster-name={{ .Values.name }}
            - --cloud-config=/etc/one/config.yaml
            - --leader-elect=true
            - --use-service-account-credentials
            - --controllers=cloud-node,cloud-node-lifecycle
          volumeMounts:
            - name: cloud-config
              mountPath: /etc/one/
              readOnly: true
      volumes:
        - name: cloud-config
          secret:
            secretName: cloud-config
      hostNetwork: true
      tolerations:
        - key: node.cloudprovider.kubernetes.io/uninitialized
          value: "true"
          effect: NoSchedule
        - key: node-role.kubernetes.io/control-plane
          operator: Exists
          effect: NoSchedule
        - key: node-role.kubernetes.io/master
          operator: Exists
          effect: NoSchedule
        - key: node.kubernetes.io/not-ready
          operator: Exists
          effect: NoSchedule
      nodeSelector:
{{- if eq .Values.capi_providers.bootstrap_provider "cabpr" }}
        node-role.kubernetes.io/control-plane: "true"
{{- else }}
        node-role.kubernetes.io/control-plane: ""
{{- end }}
{{- end -}}


{{- define "capone-cloud-provider-manifest-crs" -}}
---
apiVersion: addons.cluster.x-k8s.io/v1beta1
kind: ClusterResourceSet
metadata:
  name: {{ .Values.name }}
  namespace: {{ .Release.Namespace }}
  labels:
    cluster.x-k8s.io/cluster-name: {{ .Values.name }}
spec:
  clusterSelector:
    matchLabels:
      cluster.x-k8s.io/cluster-name: {{ .Values.name }}
  resources:
    - kind: Secret
      name: {{ .Values.name }}-capone-cloud-provider-manifest-crs
  strategy: Reconcile
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ .Values.name }}-capone-cloud-provider-manifest-crs
  namespace: {{ .Release.Namespace }}
type: addons.cluster.x-k8s.io/resource-set
data:
  cloud-controller-manager.yaml: {{ include "capone-cloud-provider-manifest" . | b64enc }}
{{- end -}}


{{- define "capone-cloud-provider-manifest-files" -}}
{{- if eq .Values.capi_providers.bootstrap_provider "cabpr" -}}
- path: /var/lib/rancher/rke2/server/manifests/capone-cloud-provider.yaml
  owner: "root:root"
  permissions: "0644"
  encoding: base64
  content: {{ include "capone-cloud-provider-manifest" . | b64enc }}
{{- end }}
{{- end -}}
