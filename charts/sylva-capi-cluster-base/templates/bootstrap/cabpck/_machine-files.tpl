{{/*
Create the Kubernetes manifest for kubevip rbac .yaml file
*/}}
{{- define "kubernetes_ck8s_vip_rbac" -}}
- path: /etc/kubernetes/manifests/kube-vip-rbac.yaml
  owner: root:root
  permissions: "0644"
  content: |
    apiVersion: v1
    kind: ServiceAccount
    metadata:
      name: kube-vip
      namespace: kube-system
    ---
    apiVersion: rbac.authorization.k8s.io/v1
    kind: ClusterRole
    metadata:
      annotations:
        rbac.authorization.kubernetes.io/autoupdate: "true"
      name: system:kube-vip-role
    rules:
      - apiGroups: [""]
        resources: ["services/status"]
        verbs: ["update"]
      - apiGroups: [""]
        resources: ["services", "endpoints"]
        verbs: ["list","get","watch", "update"]
      - apiGroups: [""]
        resources: ["nodes"]
        verbs: ["list","get","watch", "update", "patch"]
      - apiGroups: ["coordination.k8s.io"]
        resources: ["leases"]
        verbs: ["list", "get", "watch", "update", "create"]
      - apiGroups: ["discovery.k8s.io"]
        resources: ["endpointslices"]
        verbs: ["list","get","watch", "update"]
      - apiGroups: [""]
        resources: ["pods"]
        verbs: ["list"]

    ---
    kind: ClusterRoleBinding
    apiVersion: rbac.authorization.k8s.io/v1
    metadata:
      name: system:kube-vip-binding
    roleRef:
      apiGroup: rbac.authorization.k8s.io
      kind: ClusterRole
      name: system:kube-vip-role
    subjects:
    - kind: ServiceAccount
      name: kube-vip
      namespace: kube-system
{{- end }}

{{/*
Create the Kubernetes manifest for kubeadm VIP .yaml file
*/}}
{{- define "kubernetes_ck8s_vip_daemon_set" -}}
- path: /etc/kubernetes/manifests/kube-vip.yaml
  owner: root:root
  permissions: "0644"
  content: |
    apiVersion: apps/v1
    kind: DaemonSet
    metadata:
      creationTimestamp: null
      labels:
        app.kubernetes.io/name: kube-vip-ds
      name: kube-vip-ds
      namespace: kube-system
    spec:
      selector:
        matchLabels:
          app.kubernetes.io/name: kube-vip-ds
      template:
        metadata:
          creationTimestamp: null
          labels:
            app.kubernetes.io/name: kube-vip-ds
        spec:
          affinity:
            nodeAffinity:
              requiredDuringSchedulingIgnoredDuringExecution:
                nodeSelectorTerms:
                - matchExpressions:
                  - key: node-role.kubernetes.io/master
                    operator: Exists
                - matchExpressions:
                  - key: node-role.kubernetes.io/control-plane
                    operator: Exists
          containers:
          - args:
            - manager
            env:
            - name: vip_arp
              value: "true"
            - name: port
              value: "6443"
            - name: vip_nodename
              valueFrom:
                fieldRef:
                  fieldPath: spec.nodeName
            - name: vip_cidr
              value: "32"
            - name: dns_mode
              value: first
            - name: cp_enable
              value: "true"
            - name: cp_namespace
              value: kube-system
            - name: svc_enable
              value: "true"
            - name: svc_leasename
              value: plndr-svcs-lock
            - name: vip_leaderelection
              value: "true"
            - name: vip_leasename
              value: plndr-cp-lock
            - name: vip_leaseduration
              value: "5"
            - name: vip_renewdeadline
              value: "3"
            - name: vip_retryperiod
              value: "1"
            - name: address
              value: {{ .Values.cluster_virtual_ip }}
            {{- if .Values.kube_vip.bgp_lbs }}
            - name: bgp_enable
              value: "true"
            {{- range $key, $value := .Values.kube_vip.bgp_lbs }}
            - name: {{ $key }}
              value: {{ $value }}
            {{- end }}
            {{- end }}
            - name: prometheus_server
              value: :2112
            # Renovate Bot needs additional information to detect the kube-vip version:
            # renovate: registryUrl=https://ghcr.io image=kube-vip/kube-vip
            image: {{ .Values.images.kube_vip.repository }}:{{ .Values.images.kube_vip.tag }}
            imagePullPolicy: IfNotPresent
            name: kube-vip
            resources: {}
            securityContext:
              capabilities:
                add:
                - NET_ADMIN
                - NET_RAW
            volumeMounts:
            - mountPath: /etc/kubernetes/admin.conf
              name: kubeconfig
            - mountPath: /etc/hosts
              name: etchosts
          hostNetwork: true
          volumes:
          - hostPath:
              path: {{ (include "k8s-version-match" (tuple ">=1.29.0" .Values.k8s_version) | eq "true") | ternary "/etc/kubernetes/kube-vip.admin.conf" "/etc/kubernetes/admin.conf" }}
            name: kubeconfig
          - hostPath:
              path: /etc/kube-vip.hosts
            name: etchosts
          serviceAccountName: kube-vip
          tolerations:
          - effect: NoSchedule
            operator: Exists
          - effect: NoExecute
            operator: Exists
      updateStrategy: {}
- path: /etc/kube-vip.hosts
  owner: "root:root"
  permissions: "0644"
  content: 127.0.0.1 localhost kubernetes
{{- end }}

