{{- define "post-upgrade-hook" -}}
---
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ .Release.Name }}-resume-cluster-hook
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: post-upgrade
    helm.sh/hook-delete-policy: before-hook-creation #,hook-succeeded
spec:
  template:
    spec:
      serviceAccountName: {{ .Release.Name }}-post-upgrade-hook
      restartPolicy: OnFailure
      containers:
      - name: hook
        image: registry.gitlab.com/sylva-projects/sylva-elements/container-images/kube-job:v1.1.1
        command:
          - sh
          - -c
          - >-
            kubectl patch cluster.cluster.x-k8s.io {{ .Values.name }}
            --field-manager sylva-cabpr-cluster-pause-unit
            --type=merge
            --patch '{"spec":{"paused":null}}'
        securityContext:
          allowPrivilegeEscalation: false
          capabilities:
            drop:
              - ALL
          runAsNonRoot: true
          runAsUser: 1000
          privileged: false
          seccompProfile:
            type: RuntimeDefault
      securityContext:
        runAsNonRoot: true
        seccompProfile:
          type: RuntimeDefault

---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: {{ .Release.Name }}-post-upgrade-hook
  namespace: {{ .Release.Namespace }}

---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: {{ .Release.Name }}-post-upgrade-hook
  namespace: {{ .Release.Namespace }}
rules:
- apiGroups: ["cluster.x-k8s.io"]
  resources: ["clusters"]
  verbs: ["get", "list", "watch", "patch", "update"]

---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: {{ .Release.Name }}-post-upgrade-hook
  namespace: {{ .Release.Namespace }}
subjects:
- kind: ServiceAccount
  name: {{ .Release.Name }}-post-upgrade-hook
  namespace: {{ .Release.Namespace }}
roleRef:
  kind: Role
  name: {{ .Release.Name }}-post-upgrade-hook
  apiGroup: rbac.authorization.k8s.io

{{- end }}
