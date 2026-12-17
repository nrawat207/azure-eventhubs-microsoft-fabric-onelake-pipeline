# ADR 0006: Delivery semantics, deduplication and poison events

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Event Hubs and Eventstream deliver at least once. A producer retry or consumer restart can create duplicates. The spec forbids claiming exactly-once delivery. The producer also has an option to generate schema-invalid events on purpose (`InvalidEventPercentage` in `src/Producer/appsettings.json`), which tests how the pipeline handles bad data.

## Options

1. **Accept duplicates in raw, dedupe on read.** KQL view `transactions_dedup` uses `summarize arg_max(eventTimeUtc, *) by transactionId`. Silver MERGE on `transactionId` in `fabric/notebooks/silver_transactions.py`. Trade-offs: raw keeps every copy; reads pay the dedup cost.
2. **Dedupe before write.** Needs a stateful consumer. Trade-offs: a custom component, which [ADR 0001](./0001-ingestion-path.md) rejected.
3. **Claim exactly-once.** **Rejected**; not achievable end to end with these components.

Poison events: option A, validate in the consumer and send bad rows to a quarantine table. Option B, do nothing special and let bad rows land in raw and bronze.

## Decision

- Delivery is **at least once**. Deduplication happens on `transactionId` in KQL (view) and in the silver MERGE.
- The producer does **not** resend failed batches. It counts them (`producer.events.failed`), so loss is visible and not hidden by retries.
- **Poison events are not quarantined in v1.** The silver notebook deduplicates but does not validate against the contract, and the Eventstream path does no schema validation. Invalid events therefore reach raw and bronze. The contract is enforced at the producer (`contracts/transaction.v1.schema.json`, `additionalProperties: false`) and in tests, not in the pipeline. This is a known gap.

## Consequences

- Positive: no false claim of exactly-once; loss and duplicates are measurable (`tests/e2e/reconcile.py` reports stored rows, distinct IDs and duplicates).
- Negative: invalid rows can reach analytics. Consumers must filter on known-good fields until a quarantine path exists.
- Negative: the reconcile check without `--sent` cannot prove zero loss, so the pipeline does not pass it.

## Revisit when

- Schema validation or quarantine is added to the Eventstream or silver step (preferred next step).
- A consumer needs exactly-once effects, for example money movement.
