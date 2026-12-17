# ADR 0003: Partition key, ordering and hot-partition risk

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Event Hubs preserves order only within a partition. Each event must be routed to a partition, and a key controls that routing. The producer currently sends each event with `PartitionKey = accountToken` (`src/Producer/Domain/TransactionGenerator.cs`, line 72). `accountToken` is a 64-character hex hash of a synthetic account identifier.

## Options

1. **accountToken as partition key.** All transactions for one account stay in order on one partition. Trade-offs: an account with very high volume can make one partition hot, and throughput per account is capped by one partition.
2. **transactionId as partition key.** Even distribution. Trade-offs: no ordering per account, which the downstream analysis needs.
3. **Round-robin (no key).** Best distribution. Trade-offs: no ordering at all, and the partition assignment is not reproducible.
4. **Merchant or channel as key.** Trade-offs: low cardinality (5 channels), so a few partitions would carry all load.

## Decision

Use **option 1, accountToken**. Per-account ordering is a requirement for the analytics path. The hot-partition risk is accepted for the reference because the synthetic generator produces accounts with a roughly uniform distribution, so this risk is **not measured** here. The 64-hex hash keeps cardinality high enough to spread load across 32 partitions.

## Consequences

- Positive: per-account ordering is kept; the key is already in the contract.
- Negative: real workloads with skewed account activity could hot-partition. Mitigation is to monitor per-partition incoming messages and throttling metrics (see [ADR 0011](./0011-capacity-and-cost.md)) and to add a salted key if skew appears.
- The producer uses `EventHubBufferedProducerClient`, so a hot partition shows up as batch failures and is counted in `producer.events.failed`.

## Revisit when

- Per-partition metrics show sustained skew above the average.
- A consumer needs ordering that is not per account.
