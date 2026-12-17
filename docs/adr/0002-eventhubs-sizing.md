# ADR 0002: Event Hubs tier, partitions and throughput sizing

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

The target is 500 events per second sustained in dev and 5,000 events per second in the prod baseline. Each event is about 1 KB at most (see the contract in `contracts/transaction.v1.schema.json`). At 5,000 events per second that is roughly 5 MB per second of ingress, before any headroom. Partition count cannot be changed after the hub is created.

## Options

1. **Standard tier, throughput units (TU), auto-inflate.** Supports Event Hubs features we need (consumer groups, Entra auth, diagnostics). Trade-offs: capacity is billed per TU-hour; auto-inflate raises TUs but never lowers them automatically.
2. **Premium tier.** Dedicated capacity with higher limits and isolation. Trade-offs: a much higher fixed cost and more than this reference needs.
3. **Dedicated tier.** Single-tenant clusters. Trade-offs: highest fixed cost and an operational burden out of scope here.

Partition options considered: 4 for dev, 32 for prod (maximum in `infra/main.bicep`). Fewer partitions limit parallel consumers; more partitions spread load but cannot be changed later.

## Decision

- **Standard tier** for all environments.
- **Dev:** 1 TU, 4 partitions, no auto-inflate. Matches the 500 events per second target at about 0.5 MB per second.
- **Prod:** 5 TU, auto-inflate up to 10 TU, 32 partitions. 5 TU covers about 5 MB per second, which is the baseline. Auto-inflate gives headroom for bursts.
- **UAT:** 2 TU, auto-inflate up to 4 TU, 8 partitions. This is an assumption made for the reference; the owner should confirm it.

These are sizing decisions based on arithmetic from the spec, not load test results. The Event Hubs per-TU limits must be checked against current Microsoft Learn documentation before any sizing change (the limits are **not verified** in this repository).

## Consequences

- Positive: sizing is explicit and parameterised in `infra/env/*.bicepparam`.
- Negative: 32 partitions in prod cannot be reduced later; a repartition means a new hub and a migration.
- Negative: auto-inflate does not scale down, so prod cost stays at the peak TU level once reached.
- No performance result is claimed. Load testing is the only way to confirm the targets; `tests/e2e/reconcile.py` reports ingest latency when run against a live environment.

## Revisit when

- Load testing shows the targets are not met, or the 5,000 events per second baseline changes.
- Event size grows toward the 1 KB limit with more payload fields.
