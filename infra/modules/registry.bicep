@description('Azure region for the registry.')
param location string

@description('Name of the Azure Container Registry. Must be globally unique, alphanumeric, 5-50 chars.')
param registryName string

@description('Principal ID that receives AcrPull on the registry (the producer identity).')
param pullPrincipalId string

@description('Tags applied to the resource.')
param tags object = {}

var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: registryName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: false
    publicNetworkAccess: 'Enabled'
  }
}

resource acrPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, pullPrincipalId, acrPullRoleId)
  scope: registry
  properties: {
    principalId: pullPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
  }
}

@description('Login server of the registry, for example myregistry.azurecr.io.')
output loginServer string = registry.properties.loginServer
