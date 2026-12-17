# ADR 0011: Capacity and cost management

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Costs come from Event Hubs throughput units, the Fabric capacity (F SKU), Container Apps replicas, ACR, and Log Analytics. Dev environments should cost little when idle. Prod must have clear sizing rules and alerts. No cost figures are claimed in this repository; prices must be taken from the Azure pricing calculator with a date and region.

## Options

1. **Parameterised sizing per environment, scale-to-zero producer in dev, auto-inflate in prod, Fabric capacity sized from the Capacity Metrics app.** Trade-offs: sizing is a judgement that needs load test evidence.
2. **Fixed large sizes everywhere.** Trade-offs: simple, but wasteful in dev.
3. **Pause Fabric capacity when idle.** Trade-offs: supported by the platform, but it must be scripted and it interrupts the hot path, so it is only a dev option.

## Decision

- **Option 1.** Dev: 1 TU, F2, producer `minReplicas` 0 (the smoke stage raises it to 1 for checks). Prod: 5 TU with auto-inflate to 10 TU, F8 to be sized from the Capacity Metrics app after a load test.
- Alerts (Bicep `infra/modules/monitoring.bicep`): throttled requests, server errors, and incoming vs outgoing lag. Event Hubs has no native consumer-lag metric, so an owner-defined lag alert is an **open decision**.
- Cost reports must show formula, region and price date, and must be labelled as estimates. The repository holds **no** price figures.

## Consequences

- Positive: idle dev cost is small; prod sizing is explicit and reviewable.
- Negative: F8 is a placeholder until a load test is run (**NOT RUN**). Auto-inflate raises cost and does not come back down automatically.
- Negative: the consumer-lag alert is not yet implemented.

## Revisit when

- A load test measures sustained events per second on F2 and F8.
- Fabric or Event Hubs pricing changes materially; or the owner sets a budget.
