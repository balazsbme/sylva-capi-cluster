{{- define "azureApiVersions" -}}
MachinePool: cluster.x-k8s.io/v1beta1
AzureManagedControlPlane: infrastructure.cluster.x-k8s.io/v1beta1
AzureManagedCluster: infrastructure.cluster.x-k8s.io/v1beta1
AzureClusterIdentity: infrastructure.cluster.x-k8s.io/v1beta1
AzureManagedMachinePool: infrastructure.cluster.x-k8s.io/v1beta1
AzureMachinePool: infrastructure.cluster.x-k8s.io/v1beta1
AzureASOManagedCluster: infrastructure.cluster.x-k8s.io/v1alpha1
AzureASOManagedClusterTemplate: infrastructure.cluster.x-k8s.io/v1alpha1
AzureASOManagedControlPlane: infrastructure.cluster.x-k8s.io/v1alpha1
AzureASOManagedControlPlaneTemplate: infrastructure.cluster.x-k8s.io/v1alpha1
AzureASOManagedMachinePool: infrastructure.cluster.x-k8s.io/v1alpha1
AzureASOManagedMachinePoolTemplate: infrastructure.cluster.x-k8s.io/v1alpha1
ASOManagedCluster: containerservice.azure.com/v1api20240402preview
ASOManagedClustersAgentPool: containerservice.azure.com/v1api20240402preview
ASOResourceGroup: resources.azure.com/v1api20200601
{{- end -}}

{{- define "cabpk-bootstrap-cp-provider" -}}
controlplane-kind: AzureASOManagedControlPlane
controlplane:
  controlplane-resource-overlay: AzureASOManagedControlPlane-resource-overlay
{{- end -}}

{{- define "capz-infra-provider" -}}
cluster-kind: AzureASOManagedCluster
machinepool-kind: AzureASOManagedMachinePool
controlplane:
  cluster-resource-overlay: Cluster-resource-overlay
  x-cluster-resource-overlay: AzureASOManagedCluster-resource-overlay
  additional-resources: capz-controlplane-additional-resources
machinepool:
  machinepool-resource-overlay: MachinePool-resource-overlay
  x-machinepool-resource-overlay: AzureASOManagedMachinePool-resource-overlay
{{- end -}}

{{- define "capz-controlplane-additional-resources" -}}
  {{- $envAll := index . 0 -}}
  {{- $controlplane_def := index . 1 -}}

{{ include "AzureASOCredential" (tuple $envAll $envAll.Values.capz.credentials) }}

{{- end -}}
