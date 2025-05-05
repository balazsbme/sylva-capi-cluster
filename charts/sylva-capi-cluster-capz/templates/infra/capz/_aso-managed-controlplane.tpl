{{- define "AzureASOManagedControlPlane-resource-overlay" }}
  {{- $envAll := index . 0 -}}
  {{- $control_plane_def := index . 1 -}}

spec:
  version: {{ $envAll.Values.k8s_version }}
  resources:
  - apiVersion: {{ include "getApiVersion" "ASOManagedCluster" }}
    kind: ManagedCluster
    metadata:
      annotations:
        serviceoperator.azure.com/credential-from: {{ $envAll.Values.name }}-aso-credential
      name: {{ $envAll.Values.name }}
    spec:
      aadProfile:
        adminGroupObjectIDs: {{ $envAll.Values.capz.aadProfile.adminGroupObjectIDs }}
        enableAzureRBAC: {{ $envAll.Values.capz.aadProfile.enableAzureRBAC }}
        managed: {{ $envAll.Values.capz.aadProfile.managed }}
        tenantID: {{ $envAll.Values.capz.aadProfile.tenantID }}
      apiServerAccessProfile:
        enablePrivateCluster: {{ $envAll.Values.capz.apiServerAccessProfile.enablePrivateCluster }}
        {{- if $envAll.Values.capz.apiServerAccessProfile.enablePrivateCluster }}
        privateDNSZone: {{ $envAll.Values.capz.apiServerAccessProfile.privateDNSZone | default "none" }}
        enablePrivateClusterPublicFQDN: {{ $envAll.Values.capz.apiServerAccessProfile.enablePrivateClusterPublicFQDN }}
        {{- end }}
      # autoScalerProfile: {}
      autoUpgradeProfile:
        upgradeChannel: {{ $envAll.Values.capz.autoUpgradeProfile.upgradeChannel }}
      azureName: {{ $envAll.Values.name }}
      dnsPrefix: {{ $envAll.Values.name }}
      # enableRBAC: true
      identity:
        type: {{ $envAll.Values.capz.identity.type }}
        {{- if eq $envAll.Values.capz.identity.type "UserAssigned" }}
        userAssignedIdentities: {{ $envAll.Values.capz.identity.userAssignedIdentities | toYaml | nindent 8 }}
        {{- end }}
      {{- if $envAll.Values.capz.linuxProfile }}
      linuxProfile: {{ $envAll.Values.capz.linuxProfile | toYaml | nindent 8 }}
      {{- end }}
      location: {{ $envAll.Values.capz.location }}
      networkProfile:
        dnsServiceIP: {{ $envAll.Values.capz.networkProfile.dnsServiceIP }}
        kubeProxyConfig:
          enabled: {{ $envAll.Values.capz.networkProfile.kubeProxyConfig.enabled }}
        networkPlugin: {{ $envAll.Values.capz.networkProfile.networkPlugin | default "azure" }} # azure;kubenet;none
        {{- if not (eq $envAll.Values.capz.networkProfile.networkPlugin "none") }}
        networkDataplane: {{ $envAll.Values.capz.networkProfile.networkDataplane | default "azure" }} # azure;cilium
        networkPolicy: {{ $envAll.Values.capz.networkProfile.networkPolicy | default "azure" }} # azure;calico;cilium
        {{- end }}
        outboundType: {{ $envAll.Values.capz.networkProfile.outboundType }}
        podCidrs:  {{ $envAll.Values.cluster_pods_cidrs }}
        serviceCidrs: {{ $envAll.Values.cluster_services_cidrs }}
      {{- if $envAll.Values.capz.nodeResourceGroup }}
      nodeResourceGroup: {{ $envAll.Values.capz.nodeResourceGroup }}
      {{- end }}
      oidcIssuerProfile:
        enabled: {{ $envAll.Values.capz.oidcIssuerProfile.enabled }}
      owner: # resource group: kubernetes ressource name or ARMID
        name: {{ $envAll.Values.capz.resourceGroupName }}
      securityProfile:
        workloadIdentity:
          enabled: {{ $envAll.Values.capz.securityProfile.workloadIdentity.enabled }}
      servicePrincipalProfile:
        clientId: {{ $envAll.Values.capz.credentials.clientId }}
        secret: # secret reference
          name: {{ $envAll.Values.name }}-aso-credential
          key: AZURE_CLIENT_SECRET
      sku:
        name: "Base"
        tier: {{ $envAll.Values.capz.sku.tier }} # Free, Premium, Standard
      storageProfile:
        blobCSIDriver:
          enabled: {{ $envAll.Values.capz.storageProfile.blobCSIDriver.enabled }}
        diskCSIDriver:
          enabled: {{ $envAll.Values.capz.storageProfile.diskCSIDriver.enabled }}
        fileCSIDriver:
          enabled: {{ $envAll.Values.capz.storageProfile.fileCSIDriver.enabled }}
        snapshotController:
          enabled: {{ $envAll.Values.capz.storageProfile.snapshotController.enabled }}
      {{- if $envAll.Values.capz.tags }}
      tags: {{ $envAll.Values.capz.tags | toYaml | indent 8 }} # TODO: check syntax
      {{- end }}
      {{- if $envAll.Values.capz.windowsProfile }}
      windowsProfile:
        adminPassword: # secret reference
          name: {{ $envAll.Values.capz.windowsProfile.adminPassword.name }}
          key: {{ $envAll.Values.capz.windowsProfile.adminPassword.key }}
        adminUsername: {{ $envAll.Values.capz.windowsProfile.adminUsername }}
        enableCSIProxy: {{ $envAll.Values.capz.windowsProfile.enableCSIProxy }}
        licenseType: {{ $envAll.Values.capz.windowsProfile.licenseType }}
      {{- end }}
      {{- if $envAll.Values.capz.workloadAutoScalerProfile }}
      workloadAutoScalerProfile: {{ $envAll.Values.capz.workloadAutoScalerProfile | toYaml | indent 8 }} # TODO: check syntax }}
      {{- end }}
{{ include "control-plane-rollout-strategy" $envAll | indent 2 }}

{{- end }}
