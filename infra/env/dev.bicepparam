using '../main.bicep'

param env = 'dev'
param namePrefix = 'bfsitxn'
param throughputUnits = 1
param autoInflateEnabled = false
param maxThroughputUnits = 1
param partitionCount = 4
param retentionInDays = 1
param fabricSku = 'F2'
// Placeholder: replace with the Entra ID object IDs or UPNs of the capacity admins.
param fabricAdmins = [
  'REPLACE-WITH-FABRIC-ADMIN-UPN@example.com'
]
param deployFabricCapacity = true
param fabricPrincipalId = ''
param enablePrivateNetworking = false
param producerMinReplicas = 0
param producerMaxReplicas = 1
param targetEventsPerSecond = 500
