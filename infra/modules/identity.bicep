@description('Azure region for the identity.')
param location string

@description('Name of the user-assigned managed identity used by the producer.')
param identityName string

@description('Tags applied to the resource.')
param tags object = {}

resource producerIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: tags
}

@description('Resource ID of the producer identity.')
output identityId string = producerIdentity.id

@description('Principal (object) ID of the producer identity, used for role assignments.')
output principalId string = producerIdentity.properties.principalId

@description('Client ID of the producer identity, passed to the app for DefaultAzureCredential.')
output clientId string = producerIdentity.properties.clientId
