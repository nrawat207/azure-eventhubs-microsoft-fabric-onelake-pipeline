# Specification

## Objective
Publish Bicep plus Architecture Decision Records showing high-throughput BFSI transaction ingestion from Event Hubs into Microsoft Fabric OneLake, deployable from Azure DevOps.

## Data flow
.NET 10 synthetic producer (Azure Container Apps) → Event Hubs → Fabric Eventstream (workspace identity) →
(a) Eventhouse KQL database, hot path, OneLake availability enabled;
(b) Lakehouse Delta table `bronze_transactions`, analytics path.

## Event contract (`contracts/transaction.v1.schema.json`)
schemaVersion, transactionId (GUID), eventTimeUtc, accountToken (hashed, synthetic), merchantId, amountMinor (integer), currency (ISO 4217), channel (UPI|CARD|NEFT|IMPS|ATM), status, countryCode. About 1 KB maximum. Partition key: accountToken.

## Targets (to be load tested, not claims)
| Item | Dev | Prod baseline |
|---|---|---|
| Sustained events/s | 500 | 5,000 |
| Event Hubs | Standard, 1 TU, 4 partitions | Standard, 5 TU, auto-inflate 10, 32 partitions |
| Fabric capacity | F2 | F8 (size from the Capacity Metrics app) |
| p95 event-to-queryable | record | under 30 s |

Delivery is at-least-once. Deduplicate on transactionId (KQL materialized view; Delta MERGE into `silver_transactions`). Do not claim exactly-once.

## Security
- Event Hubs `disableLocalAuth: true`, TLS 1.2+.
- Producer: user-assigned managed identity, role Azure Event Hubs Data Sender on the hub.
- Fabric workspace identity: Azure Event Hubs Data Receiver on the hub.
- Parameter `enablePrivateNetworking`: VNet, private endpoint and private DNS. Eventstream then needs a streaming virtual network data gateway; document it.
- Diagnostics to Log Analytics; alerts for throttled requests, server errors and incoming vs outgoing lag.

## Deployment split
- Bicep: Event Hubs, Container Apps, identity, ACR, Key Vault (only if a real secret exists), monitoring, networking, Fabric capacity.
- Fabric REST API via Python scripts (idempotent): workspace, capacity assignment, workspace identity, Eventhouse, KQL database, Lakehouse, connection, Eventstream.
- Where an API does not support a step, write an exact manual step in `docs/runbooks/` and have the script check for it.

## Required tree
```
README.md  azure.yaml  .gitignore  LICENSE
contracts/
infra/main.bicep  infra/modules/*.bicep  infra/env/{dev,uat,prod}.bicepparam
fabric/{eventstream,kql,notebooks}/
scripts/fabric/deploy_fabric.py  scripts/assign_roles.sh  scripts/verify.sh  scripts/teardown.sh
src/Producer/  src/Producer/Dockerfile
tests/Producer.Tests/  tests/e2e/reconcile.py
.azuredevops/azure-pipelines.yml  .azuredevops/templates/*.yml
docs/{architecture,security,finops,operations,setup-guide}.md  docs/adr/  docs/runbooks/
```

## ADRs required (`docs/adr/NNNN-title.md`)
0001 ingestion path: Eventstream vs Spark Structured Streaming vs custom consumer vs Capture plus OneLake shortcut
0002 Event Hubs tier, partitions and throughput sizing
0003 partition key, ordering and hot-partition risk
0004 hot and analytics stores: Eventhouse and Lakehouse
0005 identity: workspace identity (preview) and its fallback
0006 delivery semantics, deduplication and poison events
0007 network isolation
0008 IaC split: Bicep and Fabric REST
0009 schema versioning and PII handling
0010 resilience, replay and disaster recovery
0011 capacity and cost management

## Definition of done
All backlog tasks DONE or BLOCKED with a reason; `scripts/verify.sh` exits 0; README matches the code.
