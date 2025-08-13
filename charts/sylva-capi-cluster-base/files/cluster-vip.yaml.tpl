---
apiVersion: v1
kind: Service
metadata:
  name: cluster-vip
  namespace: kube-system
  annotations:
    metallb.io/allow-shared-ip: cluster-external-ip
    metallb.io/loadBalancerIPs: {{ .Values.cluster_virtual_ip }}
spec:
  # metallb will only start handling the VIP once it has a corresponding service with endpoints
  # but we don't want that the API access (6443) relies on kube-proxy, because on agent nodes,
  # kube-proxy uses rke2-proxy that may fall-back to the VIP to access the API,
  # which could create a dead lock if endpoints are not up-to-date
  type: LoadBalancer
  loadBalancerClass: "sylva.org/metallb-class"
  ports:
  - name: rke2-proxy
    port: 54321
    protocol: TCP
    targetPort: 54321
  selector:
    component: kube-apiserver
