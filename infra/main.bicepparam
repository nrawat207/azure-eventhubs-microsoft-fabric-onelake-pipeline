using './main.bicep'

// azd deploys the dev sizing. uat and prod use infra/env/*.bicepparam through the pipeline.
param env = 'dev'
param namePrefix = 'bfsitxn'
param throughputUnits = 1
param autoInflateEnabled = false
param maxThroughputUnits = 1
param partitionCount = 4
param retentionInDays = 1
param fabricSku = 'F2'
param fabricAdmins = [
  readEnvironmentVariable('FABRIC_ADMIN_UPN', 'REPLACE-WITH-FABRIC-ADMIN-UPN@example.com')
]
param deployFabricCapacity = true
param fabricPrincipalId = ''
param enablePrivateNetworking = false
param producerMinReplicas = 0
param producerMaxReplicas = 1
param targetEventsPerSecond = 500
