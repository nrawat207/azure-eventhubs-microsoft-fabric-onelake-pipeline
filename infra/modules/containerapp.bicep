@description('Azure region for the Container Apps environment and app.')
param location string

@description('Name of the Container Apps managed environment.')
param environmentName string

@description('Name of the producer Container App.')
param appName string

@description('Log Analytics workspace resource ID for container logs.')
param logAnalyticsWorkspaceId string

@description('Resource ID of the producer user-assigned identity.')
param identityId string

@description('Client ID of the producer user-assigned identity, used by the SDK DefaultAzureCredential.')
param identityClientId string

@description('Login server of the container registry.')
param registryLoginServer string

@description('Container image. Use a placeholder on first provision; the pipeline replaces it with the built image.')
param containerImage string = 'mcr.microsoft.com/k8se/quickstart:latest'

@description('Target port the producer listens on for health probes.')
param targetPort int = 8080

@description('Fully qualified Event Hubs namespace host, for example ns.servicebus.windows.net. Not a secret.')
param eventHubsNamespaceFqdn string

@description('Event hub name.')
param eventHubName string

@description('Target events per second for this environment.')
param targetEventsPerSecond int

@description('Minimum replicas. 0 is allowed for dev; the smoke stage raises it to 1 before checks.')
@minValue(0)
param minReplicas int = 0

@description('Maximum replicas.')
@minValue(1)
param maxReplicas int = 1

@description('Resource ID of the subnet for the environment. Empty uses a Microsoft-managed network.')
param infrastructureSubnetId string = ''

@description('Tags applied to the resources.')
param tags object = {}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  name: last(split(logAnalyticsWorkspaceId, '/'))
}

resource environment 'Microsoft.App/managedEnvironments@2025-07-01' = {
  name: environmentName
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logWorkspace.properties.customerId
        sharedKey: logWorkspace.listKeys().primarySharedKey
      }
    }
    vnetConfiguration: empty(infrastructureSubnetId) ? null : {
      infrastructureSubnetId: infrastructureSubnetId
      internal: false
    }
    workloadProfiles: [
      {
        name: 'Consumption'
        workloadProfileType: 'Consumption'
      }
    ]
  }
}

resource producer 'Microsoft.App/containerApps@2025-07-01' = {
  name: appName
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identityId}': {}
    }
  }
  properties: {
    managedEnvironmentId: environment.id
    workloadProfileName: 'Consumption'
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: false
        targetPort: targetPort
        transport: 'auto'
        allowInsecure: false
      }
      registries: [
        {
          server: registryLoginServer
          identity: identityId
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'producer'
          image: containerImage
          resources: {
            cpu: json('0.5')
            memory: '1Gi'
          }
          env: [
            {
              name: 'Producer__EventHubsNamespace'
              value: eventHubsNamespaceFqdn
            }
            {
              name: 'Producer__EventHubName'
              value: eventHubName
            }
            {
              name: 'Producer__TargetEventsPerSecond'
              value: string(targetEventsPerSecond)
            }
            {
              name: 'AZURE_CLIENT_ID'
              value: identityClientId
            }
            {
              name: 'ASPNETCORE_URLS'
              value: 'http://+:${targetPort}'
            }
          ]
          probes: [
            {
              type: 'Liveness'
              httpGet: {
                path: '/healthz'
                port: targetPort
              }
            }
          ]
        }
      ]
      scale: {
        minReplicas: minReplicas
        maxReplicas: maxReplicas
      }
    }
  }
}

@description('Resource ID of the Container Apps environment.')
output environmentId string = environment.id

@description('Name of the producer Container App.')
output appName string = producer.name
