using '../main.bicep'

param env = 'prod'
param namePrefix = 'bfsitxn'
param throughputUnits = 5
param autoInflateEnabled = true
param maxThroughputUnits = 10
param partitionCount = 32
param retentionInDays = 7
param fabricSku = 'F8'
// Placeholder: replace with the Entra ID object IDs or UPNs of the capacity admins.
param fabricAdmins = [
  'REPLACE-WITH-FABRIC-ADMIN-UPN@example.com'
]
param deployFabricCapacity = true
param fabricPrincipalId = ''
param enablePrivateNetworking = true
param producerMinReplicas = 1
param producerMaxReplicas = 4
param targetEventsPerSecond = 5000
