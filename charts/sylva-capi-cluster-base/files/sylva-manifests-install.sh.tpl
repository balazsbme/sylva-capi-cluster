#!/bin/bash

# on installation of the _first_ node, we install MetalLB
# (nodes that come up after the first one will have "server: https://<VIP>:9345" in /etc/rancher/rke2/config.yaml)
kubectl="/var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml"
if ! grep -q "^server: " /etc/rancher/rke2/config.yaml; then
    {{ if .Values.helm_extra_ca_certs.default | default "" -}}
    if [ -f /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem ]; then
      echo "Defining rke2-helmchart-repo-ca ConfigMap"
      $kubectl create configmap -n kube-system --from-file=/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem rke2-helmchart-repo-ca
    fi
    {{- end }}
    echo "Installing CNI"
    {{- if (eq .Values.cni.default_provider "calico") }}
    $kubectl apply -f /opt/sylva/rke2/manifests/rke2-calico-crd.yaml
    while ! $kubectl get -n kube-system job helm-install-rke2-calico-crd ; do sleep 5; done
    $kubectl -n kube-system wait job helm-install-rke2-calico-crd --for=condition=Complete --timeout=300s
    {{- end }}
    $kubectl apply -f /opt/sylva/rke2/manifests/rke2-{{ .Values.cni.default_provider}}-config.yaml
    $kubectl apply -f /opt/sylva/rke2/manifests/rke2-{{ .Values.cni.default_provider }}.yaml
    echo "Waiting for Calico to be ready..."
    while ! $kubectl get -n kube-system job helm-install-rke2-{{ .Values.cni.default_provider }} ; do sleep 5; done
    $kubectl -n kube-system wait job helm-install-rke2-{{ .Values.cni.default_provider }} --for=condition=Complete --timeout=600s
    $kubectl apply -f /opt/sylva/rke2/manifests/rke2-coredns.yaml
    echo "Waiting for Coredns to be ready..."
    while ! $kubectl get -n kube-system job helm-install-rke2-coredns; do sleep 5; done
    $kubectl -n kube-system wait job helm-install-rke2-coredns --for=condition=Complete --timeout=300s
    echo "Installing Metallb"
    {{ if .Values.helm_extra_ca_certs.default | default "" -}}
    if [ -f /opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem ]; then
      $kubectl create namespace metallb-system
      $kubectl create configmap -n metallb-system --from-file=/opt/sylva/rke2/manifests/rke2-helmchart-repo-ca.pem rke2-helmchart-repo-ca
    fi
    {{- end }}
    $kubectl apply -f /opt/sylva/rke2/manifests/metallb.yaml
    echo "Waiting for Metallb to be ready..."
    while ! $kubectl get -n metallb-system service metallb-webhook-service; do sleep 5; done
    $kubectl -n metallb-system wait deployment metallb-controller --for=jsonpath='{.status.readyReplicas}'=1 --timeout=300s
    echo "Create/update metallb resources to be controlled by Helm"
    $kubectl apply -f /opt/sylva/rke2/manifests/metallb-resources.yaml
    echo "Creating kubernetes-vip service"
    $kubectl apply -f /opt/sylva/rke2/manifests/cluster-vip.yaml
    echo "Waiting for the vip to be advertised"
    $kubectl -n kube-system wait svc cluster-vip --for=jsonpath='{.status.loadBalancer.ingress[0].ip}'='{{ .Values.cluster_virtual_ip }}'
    echo "Cleanup helm.cattle.io resources for metallb and calico"
    $kubectl -n metallb-system delete cm chart-content-metallb chart-content-metallb-resources
    $kubectl -n metallb-system delete secret chart-values-metallb chart-values-metallb-resources
    $kubectl -n metallb-system delete secret -l name=metallb,owner=helm
    $kubectl -n metallb-system delete secret -l name=metallb-resources,owner=helm
    $kubectl -n metallb-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' metallb metallb-resources
    $kubectl -n metallb-system delete helmchart metallb metallb-resources
    $kubectl -n kube-system delete cm chart-content-rke2-calico chart-content-rke2-calico-crd
    $kubectl -n kube-system delete secret chart-values-rke2-calico chart-values-rke2-calico-crd
    $kubectl -n kube-system delete secret -l 'name in (rke2-calico, rke2-calico-crd)',owner=helm
    $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-calico rke2-calico-crd
    $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-calico rke2-calico-crd
    $kubectl annotate felixconfiguration default meta.helm.sh/release-name=rke2-calico
    $kubectl annotate felixconfiguration default  meta.helm.sh/release-namespace=kube-system
    $kubectl label  felixconfiguration default  app.kubernetes.io/managed-by=Helm
    $kubectl -n kube-system delete cm chart-content-rke2-coredns
    $kubectl -n kube-system delete secret chart-values-rke2-coredns
    $kubectl -n kube-system delete secret -l name=rke2-coredns,owner=helm
    $kubectl -n kube-system patch helmchart --type merge -p '{"metadata":{"finalizers": [], "annotations":{"helmcharts.helm.cattle.io/unmanaged":""}}}' rke2-coredns
    $kubectl -n kube-system delete helmchart.helm.cattle.io rke2-coredns
fi
