targetScope = 'resourceGroup'

@description('Deployment environment. Drives naming and sizing defaults.')
@allowed([
  'dev'
  'uat'
  'prod'
])
param env string

@description('Azure region for all resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Short lowercase alphanumeric prefix used in resource names, 3-8 chars.')
@minLength(3)
@maxLength(8)
param namePrefix string = 'bfsitxn'

@description('Event Hubs throughput units at deployment time.')
@minValue(1)
@maxValue(40)
param throughputUnits int = 1

@description('Enable auto-inflate of Event Hubs throughput units.')
param autoInflateEnabled bool = false

@description('Upper bound for auto-inflate.')
@minValue(1)
@maxValue(40)
param maxThroughputUnits int = 1

@description('Number of Event Hubs partitions. Cannot be changed after creation.')
@minValue(1)
@maxValue(32)
param partitionCount int = 4

@description('Event Hubs message retention in days.')
@minValue(1)
@maxValue(7)
param retentionInDays int = 1

@description('Fabric capacity SKU.')
@allowed([
  'F2'
  'F4'
  'F8'
  'F16'
  'F32'
  'F64'
])
param fabricSku string = 'F2'

@description('Entra ID object IDs or UPNs that administer the Fabric capacity. Placeholders must be replaced by the owner.')
param fabricAdmins array

@description('Create a new Fabric capacity. Set false to reuse an existing capacity by name.')
param deployFabricCapacity bool = true

@description('Principal ID of the Fabric workspace identity. Leave empty on first deploy; scripts/assign_roles.sh assigns the Data Receiver role after the identity exists.')
param fabricPrincipalId string = ''

@description('Deploy private endpoints and a Container Apps VNet subnet.')
param enablePrivateNetworking bool = false

@description('Producer container image. Placeholder until the pipeline pushes the built image.')
param producerImage string = 'mcr.microsoft.com/k8se/quickstart:latest'

@description('Producer minimum replicas. The smoke stage raises this to 1 before checks.')
@minValue(0)
@maxValue(10)
param producerMinReplicas int = 0

@description('Producer maximum replicas.')
@minValue(1)
@maxValue(10)
param producerMaxReplicas int = 1

@description('Target synthetic events per second for the producer.')
@minValue(1)
param targetEventsPerSecond int = 500

@description('Optional Azure Monitor action group resource ID for alerts. Empty creates alerts without notifications.')
param actionGroupId string = ''

@description('Tags applied to all resources.')
param tags object = {
  workload: 'bfsi-transaction-pipeline'
  environment: env
  owner: 'platform-team'
}

var suffix = uniqueString(resourceGroup().id)
var workloadName = '${namePrefix}-${env}'

module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring'
  params: {
    location: location
    workspaceName: '${workloadName}-law'
    tags: tags
  }
}

module identity 'modules/identity.bicep' = {
  name: 'identity'
  params: {
    location: location
    identityName: '${workloadName}-producer-id'
    tags: tags
  }
}

module eventHubs 'modules/eventhubs.bicep' = {
  name: 'eventhubs'
  params: {
    location: location
    namespaceName: '${workloadName}-ehns-${suffix}'
    throughputUnits: throughputUnits
    autoInflateEnabled: autoInflateEnabled
    maxThroughputUnits: maxThroughputUnits
    partitionCount: partitionCount
    retentionInDays: retentionInDays
    producerPrincipalId: identity.outputs.principalId
    fabricPrincipalId: fabricPrincipalId
    logAnalyticsWorkspaceId: monitoring.outputs.workspaceId
    actionGroupId: actionGroupId
    disablePublicNetworkAccess: enablePrivateNetworking
    tags: tags
  }
}

module network 'modules/network.bicep' = if (enablePrivateNetworking) {
  name: 'network'
  params: {
    location: location
    namePrefix: workloadName
    eventHubsNamespaceId: eventHubs.outputs.namespaceId
    tags: tags
  }
}

module fabricCapacity 'modules/fabric-capacity.bicep' = if (deployFabricCapacity) {
  name: 'fabric-capacity'
  params: {
    location: location
    capacityName: '${namePrefix}${env}fc${suffix}'
    skuName: fabricSku
    administrators: fabricAdmins
    tags: tags
  }
}

module registry 'modules/registry.bicep' = {
  name: 'registry'
  params: {
    location: location
    registryName: '${namePrefix}${env}acr${suffix}'
    pullPrincipalId: identity.outputs.principalId
    tags: tags
  }
}

module containerApp 'modules/containerapp.bicep' = {
  name: 'container-app'
  params: {
    location: location
    environmentName: '${workloadName}-cae'
    appName: '${workloadName}-producer'
    logAnalyticsWorkspaceId: monitoring.outputs.workspaceId
    identityId: identity.outputs.identityId
    identityClientId: identity.outputs.clientId
    registryLoginServer: registry.outputs.loginServer
    containerImage: producerImage
    eventHubsNamespaceFqdn: eventHubs.outputs.namespaceFqdn
    eventHubName: eventHubs.outputs.eventHubName
    targetEventsPerSecond: targetEventsPerSecond
    minReplicas: producerMinReplicas
    maxReplicas: producerMaxReplicas
    infrastructureSubnetId: network.?outputs.acaSubnetId ?? ''
    tags: tags
  }
}

@description('Event Hubs namespace host name. Not a secret.')
output eventHubsNamespaceFqdn string = eventHubs.outputs.namespaceFqdn

@description('Event hub name.')
output eventHubName string = eventHubs.outputs.eventHubName

@description('Fabric consumer group used by the Eventstream.')
output fabricConsumerGroup string = eventHubs.outputs.consumerGroup

@description('Container registry login server.')
output registryLoginServer string = registry.outputs.loginServer

@description('Producer Container App name.')
output producerAppName string = containerApp.outputs.appName

@description('Producer identity principal ID, needed by scripts/assign_roles.sh for ops checks.')
output producerPrincipalId string = identity.outputs.principalId
