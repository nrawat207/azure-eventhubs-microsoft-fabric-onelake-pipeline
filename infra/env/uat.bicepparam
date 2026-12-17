using '../main.bicep'

// UAT sizing is not specified in SPEC.md. These values are an assumed midpoint between dev and prod.
param env = 'uat'
param namePrefix = 'bfsitxn'
param throughputUnits = 2
param autoInflateEnabled = true
param maxThroughputUnits = 4
param partitionCount = 8
param retentionInDays = 3
param fabricSku = 'F2'
// Placeholder: replace with the Entra ID object IDs or UPNs of the capacity admins.
param fabricAdmins = [
  'REPLACE-WITH-FABRIC-ADMIN-UPN@example.com'
]
param deployFabricCapacity = true
param fabricPrincipalId = ''
param enablePrivateNetworking = true
param producerMinReplicas = 1
param producerMaxReplicas = 2
param targetEventsPerSecond = 1000
