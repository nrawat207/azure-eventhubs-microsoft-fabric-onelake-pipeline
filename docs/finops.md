# FinOps

This document explains what drives cost in this architecture and how to control it. It contains **no price figures**. Check the Azure pricing pages and the Fabric capacity calculator for current numbers, with the date, region, and source recorded.

## Cost drivers

| Resource | Driver | Control in this repo |
|---|---|---|
| Event Hubs Standard | Throughput units (TU), and auto-inflate up to the maximum | `throughputUnits`, `autoInflateEnabled`, `maxThroughputUnits` in [infra/env/](../infra/env/) |
| Event Hubs retention | Retention days | `retentionInDays` (dev uses 1) |
| Fabric capacity | Capacity SKU (F2 dev, F8 prod baseline) | `fabricSku`, `deployFabricCapacity` in [infra/env/](../infra/env/) |
| Container Apps | Replicas and vCPU and memory | `producerMinReplicas` (dev 0), `producerMaxReplicas` (dev 1) |
| Azure Container Registry | Registry tier and storage | [infra/modules/registry.bicep](../infra/modules/registry.bicep) |
| Log Analytics | Ingested data volume and retention | [infra/modules/monitoring.bicep](../infra/modules/monitoring.bicep) |
| OneLake storage | Stored Delta and KQL data | Retention policies in [fabric/kql/](../fabric/kql/) |

## Sizing

- Dev runs at 500 events per second, with 1 TU, 4 partitions, and F2. These are targets to measure, not claims.
- Prod baseline is 5,000 events per second, with 5 TU, auto-inflate to 10, 32 partitions, and F8. Size F8 from the Fabric Capacity Metrics app after a load test. See [ADR 0011](./adr/0011-capacity-and-cost.md).
- UAT sizing (2 TU, auto-inflate to 4, 8 partitions, F2) is an assumption and needs owner confirmation.

## Controls to use

1. **Scale to zero in dev.** Keep `producerMinReplicas = 0`. Run the producer only when testing.
2. **Pause Fabric capacity** when it is not in use. Use the Azure portal or the Fabric capacity API. Confirm the pause in the Capacity Metrics app.
3. **Tear down dev** with [scripts/teardown.sh](../scripts/teardown.sh) when the environment is no longer needed. It requires `--yes`.
4. **Keep retention short** outside prod.
5. **Cap auto-inflate** with `maxThroughputUnits`. An uncapped setting lets cost grow with traffic.

## Monitoring spend

- Use Azure Cost Management with a tag filter on the `tags` parameter in [infra/main.bicep](../infra/main.bicep).
- Review the Fabric Capacity Metrics app for CU use and throttling.
- Review Event Hubs throttled-request metrics. Throttling means the TU is too low, which can cause retries and extra cost.

## Open items

- The alert on consumer lag is not implemented. Event Hubs does not expose a native consumer-lag metric. See [ADR 0011](./adr/0011-capacity-and-cost.md).
- No budget alert is created by this repository. Create one in Cost Management for each subscription.
