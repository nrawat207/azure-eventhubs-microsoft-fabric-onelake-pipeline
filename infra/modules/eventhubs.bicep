@description('Azure region for the namespace.')
param location string

@description('Name of the Event Hubs namespace. Globally unique, 6-50 chars.')
param namespaceName string

@description('Name of the event hub that receives transactions.')
param eventHubName string = 'transactions'

@description('Consumer group used by the Fabric Eventstream. Must not be $Default.')
param consumerGroupName string = 'fabric-eventstream'

@description('Event Hubs tier. Standard is required for consumer groups beyond $Default and auto-inflate.')
@allowed([
  'Standard'
])
param tier string = 'Standard'

@description('Throughput units at deployment time.')
@minValue(1)
@maxValue(40)
param throughputUnits int = 1

@description('Enable auto-inflate of throughput units.')
param autoInflateEnabled bool = false

@description('Upper bound for auto-inflate. Ignored when autoInflateEnabled is false.')
@minValue(1)
@maxValue(40)
param maxThroughputUnits int = 1

@description('Number of partitions. Cannot be changed after creation.')
@minValue(1)
@maxValue(32)
param partitionCount int = 4

@description('Message retention in days (Standard allows 1-7).')
@minValue(1)
@maxValue(7)
param retentionInDays int = 1

@description('Principal ID of the producer identity that receives Azure Event Hubs Data Sender on the hub.')
param producerPrincipalId string

@description('Principal ID of the Fabric workspace identity. Empty until the identity exists; then assigned by scripts/assign_roles.sh.')
param fabricPrincipalId string = ''

@description('Log Analytics workspace ID for diagnostics and alerts.')
param logAnalyticsWorkspaceId string

@description('Action group resource ID for alerts. Leave empty to create alerts without notifications.')
param actionGroupId string = ''

@description('Disable public network access. Set true when private networking is enabled.')
param disablePublicNetworkAccess bool = false

@description('Tags applied to the resources.')
param tags object = {}

var azureEventHubsDataSenderRoleId = '2b629674-e913-4c01-ae53-ef4638d8f975'
var azureEventHubsDataReceiverRoleId = 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde'

resource namespace 'Microsoft.EventHub/namespaces@2026-01-01' = {
  name: namespaceName
  location: location
  tags: tags
  sku: {
    name: tier
    tier: tier
    capacity: throughputUnits
  }
  properties: {
    minimumTlsVersion: '1.2'
    disableLocalAuth: true
    isAutoInflateEnabled: autoInflateEnabled
    maximumThroughputUnits: autoInflateEnabled ? maxThroughputUnits : 0
    publicNetworkAccess: disablePublicNetworkAccess ? 'Disabled' : 'Enabled'
  }
}

resource hub 'Microsoft.EventHub/namespaces/eventhubs@2026-01-01' = {
  parent: namespace
  name: eventHubName
  properties: {
    partitionCount: partitionCount
    messageRetentionInDays: retentionInDays
    status: 'Active'
  }
}

resource fabricConsumerGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2026-01-01' = {
  parent: hub
  name: consumerGroupName
  properties: {}
}

resource producerSender 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hub.id, producerPrincipalId, azureEventHubsDataSenderRoleId)
  scope: hub
  properties: {
    principalId: producerPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', azureEventHubsDataSenderRoleId)
  }
}

resource fabricReceiver 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(fabricPrincipalId)) {
  name: guid(hub.id, fabricPrincipalId, azureEventHubsDataReceiverRoleId)
  scope: hub
  properties: {
    principalId: fabricPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', azureEventHubsDataReceiverRoleId)
  }
}

resource namespaceDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'send-to-log-analytics'
  scope: namespace
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

var alertActions = empty(actionGroupId) ? [] : [
  {
    actionGroupId: actionGroupId
  }
]

resource throttledAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namespaceName}-throttled-requests'
  location: 'global'
  tags: tags
  properties: {
    description: 'Event Hubs rejected requests because of throughput limits.'
    severity: 2
    enabled: true
    scopes: [
      namespace.id
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'ThrottledRequests'
          metricName: 'ThrottledRequests'
          metricNamespace: 'Microsoft.EventHub/namespaces'
          operator: 'GreaterThan'
          threshold: 0
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: alertActions
  }
}

resource serverBusyAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namespaceName}-server-busy'
  location: 'global'
  tags: tags
  properties: {
    description: 'Event Hubs returned server-busy errors (transient capacity pressure).'
    severity: 2
    enabled: true
    scopes: [
      namespace.id
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'ServerBusyErrors'
          metricName: 'ServerBusyErrors'
          metricNamespace: 'Microsoft.EventHub/namespaces'
          operator: 'GreaterThan'
          threshold: 0
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: alertActions
  }
}

@description('Resource ID of the Event Hubs namespace.')
output namespaceId string = namespace.id

@description('Fully qualified namespace host, for example ns.servicebus.windows.net. Not a secret.')
output namespaceFqdn string = '${namespace.name}.servicebus.windows.net'

@description('Name of the event hub.')
output eventHubName string = hub.name

@description('Name of the Fabric consumer group.')
output consumerGroup string = fabricConsumerGroup.name
