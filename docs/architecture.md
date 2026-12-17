# Architecture

This reference architecture shows high-throughput, synthetic BFSI transaction ingestion from Azure Event Hubs into Microsoft Fabric. Data lands in an Eventhouse for hot queries and in a Lakehouse for analytics on OneLake.

## Data flow

```mermaid
flowchart LR
    P[".NET 10 producer<br/>Azure Container Apps<br/>(synthetic data)"] -->|AMQP, Entra ID<br/>Data Sender| EH["Event Hubs<br/>Standard, partitioned<br/>key = accountToken"]
    EH -->|Eventstream<br/>workspace identity<br/>Data Receiver| ES["Fabric Eventstream<br/>(preview connector)"]
    ES --> KQL["Eventhouse KQL database<br/>raw_transactions<br/>transactions_dedup view"]
    ES --> LH["Lakehouse<br/>bronze_transactions (Delta)<br/>silver_transactions (MERGE)"]
    KQL -->|OneLake availability<br/>(mirroring policy)| OL[("OneLake Delta tables")]
    LH --> OL
```

## Components

| Component | What it does | Where it is defined |
|---|---|---|
| Producer | Generates contract-valid synthetic transactions, sends them in batches, and applies rate control and retries. | [src/Producer/](../src/Producer/) |
| Event Hubs | Buffers events. Partition key is `accountToken`. Entra ID only (`disableLocalAuth: true`). | [infra/modules/eventhubs.bicep](../infra/modules/eventhubs.bicep) |
| Eventstream | Routes events from Event Hubs to both destinations. Uses workspace identity (preview). | [fabric/eventstream/](../fabric/eventstream/) |
| Eventhouse | Hot path. Raw table, dedup view, and OneLake availability. | [fabric/kql/](../fabric/kql/) |
| Lakehouse | Analytics path. Bronze and silver Delta tables. | [fabric/notebooks/](../fabric/notebooks/) |
| Azure DevOps pipeline | Validates, deploys infrastructure, builds the producer image, runs the Fabric scripts, and smoke-tests. | [.azuredevops/](../.azuredevops/) |

## Contract

Events follow [contracts/transaction.v1.schema.json](../contracts/transaction.v1.schema.json) (JSON Schema draft 2020-12, `additionalProperties: false`). The contract targets a serialized size under about 1 KB. Nothing in code enforces that limit. The partition key is `accountToken`, a SHA-256 hash of a synthetic account identifier.

## Delivery semantics

Delivery is at-least-once. Duplicates are removed on `transactionId`, in the KQL `transactions_dedup` view and in the silver Delta MERGE. The architecture does not claim exactly-once delivery. See [ADR 0006](./adr/0006-delivery-semantics.md).

## Deployment split

- **Bicep** creates Azure resources: Event Hubs, Container Apps, identities, ACR, monitoring, optional networking, and Fabric capacity.
- **Python over Fabric REST** creates Fabric items idempotently: workspace, capacity assignment, workspace identity, Eventhouse, KQL database, Lakehouse, and Eventstream.

See [ADR 0008](./adr/0008-iac-split.md).

## Decisions

All architecture decisions are in [docs/adr/](./adr/). Start with [ADR 0001](./adr/0001-ingestion-path.md) and [ADR 0004](./adr/0004-hot-and-analytics-stores.md).

## Status of this design

- The design is a reference, not a production-proven system. No load test has been run. Throughput and latency targets in the [README](../README.md) are to be measured, not claimed.
- Preview features in use: Fabric workspace identity, the Eventstream Event Hubs source, and the Eventstream Eventhouse destination. Each may change.
