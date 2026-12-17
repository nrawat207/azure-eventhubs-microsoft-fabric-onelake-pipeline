# ADR 0010: Resilience, replay and disaster recovery

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Transient errors (server busy, throttling, container restarts) are expected. The pipeline must recover without manual steps where possible and must allow replay of recent events. Regional disaster recovery is a separate question.

## Options

1. **Single region, retry in SDK, replay from Event Hubs retention, Lakehouse as the durable record.** Trade-offs: a regional outage stops ingestion until the region recovers.
2. **Geo-disaster recovery pairing for Event Hubs.** Trade-offs: a higher tier is required and the failover is a manual, tested procedure. Whether it is available on Standard tier is **to be verified** on Learn.
3. **Multi-region active-active.** Trade-offs: double cost and a much larger design; out of scope.

## Decision

- **Option 1.** The producer uses the Event Hubs client retry policy (`MaxRetries` in `src/Producer/appsettings.json`) and does not resend failed batches; failures are counted.
- Event Hubs retention is 1 day in dev and is configurable up to 7 days (`retentionInDays` in `infra/main.bicep`). Replay is possible within that window by re-reading from an earlier offset.
- The Lakehouse Delta table is the long-term copy. Retention beyond the hub window depends on Lakehouse retention, not the hub.
- Geo-DR is **not** implemented. Recovery is: redeploy from Bicep and the Fabric scripts into another region, then replay within the hub retention window if the hub data is still available.

## Consequences

- Positive: simple recovery story; no manual failover in the default design.
- Negative: data written during a regional outage is lost if the hub is unavailable and not replayed. Recovery time and recovery point have **not been measured**.
- Negative: replay from Event Hubs into Eventstream is not automated by the scripts.

## Revisit when

- The business sets a recovery point or recovery time objective.
- Geo-DR is required for a customer environment.
