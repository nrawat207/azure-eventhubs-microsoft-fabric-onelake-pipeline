---
name: bicep-eventhubs-fabric
description: Write or review Bicep for Event Hubs, Fabric capacity, identity, networking and monitoring. Use for anything under infra/.
---
## Steps
1. Check the latest stable API version on Microsoft Learn for each resource type.
2. Modules: monitoring, identity, network (conditional), eventhubs, fabric-capacity, registry, containerapp.
3. Event Hubs: namespace, hub, consumer group `fabric-eventstream`, `disableLocalAuth: true`, auto-inflate, partitions and retention from params, diagnostics, alerts.
4. `Microsoft.Fabric/capacities`: sku `{ name: F2|F8, tier: 'Fabric' }`, admins from a parameter. Allow `deployFabricCapacity=false` to reuse an existing capacity.
5. The workspace identity exists only after Fabric setup, so its Data Receiver role is assigned by `scripts/assign_roles.sh` (or a second Bicep pass with its principal ID).
6. Container App needs AcrPull before the image deploys; use a placeholder image on first provision.
## Check
`az bicep build -f infra/main.bicep && az bicep lint -f infra/main.bicep`
