# ADR 0001: Ingestion path from Event Hubs to Fabric

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Transactions arrive on Azure Event Hubs and must reach two places: a Fabric Eventhouse KQL database for the hot path and a Lakehouse Delta table `bronze_transactions` for analytics. We need a path that is managed, secured with Entra ID, and simple to operate in a reference architecture. Eventstream is in preview for some of its connectors and destinations, so that risk must be recorded.

## Options

1. **Fabric Eventstream** (Event Hubs source, Eventhouse and Lakehouse destinations). Managed, no-code routing, workspace identity support. Trade-offs: preview features for some connectors, and limited control over parsing and checkpointing. Its JSON template is in `fabric/eventstream/`.
2. **Spark Structured Streaming** in a Fabric notebook. Full control over parsing and checkpoints. Trade-offs: Spark session cost on the capacity, more code to own, and a longer path to the hot store.
3. **Custom consumer** (.NET or Python) on Container Apps writing to Eventhouse with queued ingestion. Full control. Trade-offs: we own checkpointing, scaling, retries and an extra service to secure and monitor.
4. **Event Hubs Capture plus OneLake shortcut.** Zero code, writes Avro files. Trade-offs: batch-oriented (files are written on a time or size window), so it cannot serve the hot path, and it does not fit the Eventhouse requirement.

## Decision

Use **option 1, Fabric Eventstream**, for both destinations. It is the only option that meets the hot-path and Lakehouse requirements with managed checkpoints and no custom consumer code. Option 4 is rejected because of batch latency. Option 3 is kept as the fallback if Eventstream cannot meet the throughput target in load testing.

## Consequences

- Positive: less code to own; checkpoints and scaling are managed by Fabric; the Event Hubs connection uses Entra ID (see [ADR 0005](./0005-identity.md)).
- Negative: some connector behaviour is preview and may change. Parsing options are limited, so schema validation is not done in the pipeline (see [ADR 0006](./0006-delivery-semantics.md)).
- Operational: the Eventstream definition is a template deployed by `scripts/fabric/deploy_fabric.py`. Its schema is **not verified** against the live API in this repository (see PROGRESS.md, Unverified).

## Revisit when

- Eventstream drops the preview label for the Event Hubs source or the Eventhouse destination.
- Load tests show Eventstream cannot sustain the target events per second in the prod baseline.
