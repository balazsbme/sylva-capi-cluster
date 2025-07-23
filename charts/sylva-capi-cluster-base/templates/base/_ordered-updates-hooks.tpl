{{- define "ordered-updates-hooks" -}}
{{- if and (tuple . "cluster-resource" | include "in-resource-groups") .Values.update_MDs_after_CP }}
{{ $controlplane_kind :=  include "controlplane-providers" .Values.capi_providers | fromYaml | dig "bootstrap" "controlplane-kind" "" }}
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: {{ .Release.Name }}-ordered-updates-hooks
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: pre-install,pre-upgrade
    helm.sh/hook-weight: "-5"
    helm.sh/hook-delete-policy: before-hook-creation
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: {{ .Release.Name }}-ordered-updates-hooks
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: pre-install,pre-upgrade
    helm.sh/hook-weight: "-5"
    helm.sh/hook-delete-policy: before-hook-creation
rules:
- apiGroups: ["cluster.x-k8s.io"]
  resources: ["clusters", "machinedeployments", "machines"]
  verbs: ["get", "list", "watch", "patch", "update"]
- apiGroups: ["controlplane.cluster.x-k8s.io"]
  resources: ["{{ $controlplane_kind | lower }}s"]
  verbs: ["get", "list", "watch", "patch", "update"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: {{ .Release.Name }}-ordered-updates-hooks
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: pre-install,pre-upgrade
    helm.sh/hook-weight: "-5"
    helm.sh/hook-delete-policy: before-hook-creation
subjects:
- kind: ServiceAccount
  name: {{ .Release.Name }}-ordered-updates-hooks
  namespace: {{ .Release.Namespace }}
roleRef:
  kind: Role
  name: {{ .Release.Name }}-ordered-updates-hooks
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ .Release.Name }}-pause-md-hook
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: pre-install,pre-upgrade
    helm.sh/hook-delete-policy: before-hook-creation
spec:
  backoffLimit: 10000
  template:
    spec:
      serviceAccountName: {{ .Release.Name }}-ordered-updates-hooks
      restartPolicy: OnFailure
      containers:
      - name: hook
        image: registry.gitlab.com/sylva-projects/sylva-elements/container-images/kube-job:v1.1.1
        command:
          - /bin/bash
          - -c
          - |
            set -e
            CLUSTER_NAME={{ .Values.name }}

            echo "--- [$(date -uIs)] pausing machine deployments ..."
            kubectl annotate machinedeployments -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} cluster.x-k8s.io/paused=""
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
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ .Release.Name }}-resume-md-hook
  namespace: {{ .Release.Namespace }}
  annotations:
    helm.sh/hook: post-install,post-upgrade
    helm.sh/hook-delete-policy: before-hook-creation
spec:
  backoffLimit: 10000
  template:
    spec:
      serviceAccountName: {{ .Release.Name }}-ordered-updates-hooks
      restartPolicy: OnFailure
      containers:
      - name: hook
        image: registry.gitlab.com/sylva-projects/sylva-elements/container-images/kube-job:v1.1.1
        command:
          - /bin/bash
          - -c
          - |
            set -e
            set -o pipefail

            CLUSTER_NAME={{ .Values.name }}
            CP_KIND={{ $controlplane_kind  }}
            RELEASE_REVISION={{ .Release.Revision }}
            WAIT_TIMEOUT=1800s

            function exit_trap() {
              echo "--- [$(date -uIs)] summary of resources"
              kubectl get $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME}
              kubectl get machines -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME}
            }
            trap exit_trap EXIT

            if kubectl get clusters.cluster.x-k8s.io ${CLUSTER_NAME} -o json | jq -e '.spec.paused == true' >/dev/null; then
              echo "--- [$(date -uIs)] cluster is paused, we can't wait for the controlplane to be Ready, resuming machine deployments"
              kubectl annotate machinedeployments -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} cluster.x-k8s.io/paused-
              exit 0
            fi

            echo "--- [$(date -uIs)] waiting for control plane to be updated by the chart..."
            kubectl wait $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} \
              --for=jsonpath='{.spec.machineTemplate.metadata.annotations.sylva-capi-cluster-helm-revision}'=$RELEASE_REVISION --timeout $WAIT_TIMEOUT

            echo "--- [$(date -uIs)] waiting for control plane controller to handle the update..."
            CP_GENERATION=$(kubectl get $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} -o jsonpath='{.items[0].metadata.generation}')
            kubectl wait $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} \
              --for=jsonpath='{.status.observedGeneration}'=$CP_GENERATION

            echo "--- [$(date -uIs)] waiting for controlplane machines to be updated by the controller"
            kubectl wait machines -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} -l cluster.x-k8s.io/control-plane="" \
              --for=jsonpath='{.metadata.annotations.sylva-capi-cluster-helm-revision}'=$RELEASE_REVISION

            # This is not very clean but unfortunately necessary as all conditions defined later may be verified
            # whereas a rolling update is pending. The controller updates observedGeneration and machines metadata,
            # but does not start the rolling update immediately (see https://gitlab.com/sylva-projects/sylva-core/-/jobs/10844958273)
            # This should be safe anyway, as thanks to the previous checks, we're ensured that the controller is alive.
            echo "--- [$(date -uIs)] give some more chances to the controller to start handling any upgrade"
            sleep 30

            # Use the same conditions as ones defined in https://github.com/kubernetes-sigs/cluster-api/blob/v1.10.4/internal/contract/controlplane.go#L245-L251
            CP_REPLICAS=$(kubectl get $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} -o jsonpath='{.items[0].spec.replicas}')
            echo "--- [$(date -uIs)] waiting for controlplane update to complete ..."
            while ! kubectl get $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} -o json | \
                jq -e --arg replicas $CP_REPLICAS '.items[0] | (.status.replicas | tostring == $replicas) and
                                                               (.status.readyReplicas | tostring == $replicas) and
                                                               (.status.updatedReplicas | tostring == $replicas) and
                                                               ((.status.unavailableReplicas // 0) == 0 ) and
                                                               (.status.conditions[] | select(.type == "Ready") | .status == "True")'; do
                echo "[$(date -uIs)] Waiting for cp to be ready"
                sleep 2
            done

            echo "--- [$(date -uIs)] debugging controlplane"
            kubectl get $CP_KIND -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} -o yaml

            echo "--- [$(date -uIs)] resuming machine deployments ..."
            kubectl annotate machinedeployments -l cluster.x-k8s.io/cluster-name=${CLUSTER_NAME} cluster.x-k8s.io/paused-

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
{{ end }}
{{ end }}
