# ADR 0009: Schema versioning and PII handling

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Consumers in Fabric depend on the event shape. Producers and consumers change at different times, so the contract must be versioned. The data is synthetic, but the design must show how real personal data would be kept out of the pipeline.

## Options

1. **Versioned JSON Schema, with `schemaVersion` in each event.** The file is named for its version (`contracts/transaction.v1.schema.json`). Trade-offs: consumers must handle more than one version when a new one ships.
2. **Avro or Protobuf with a schema registry.** Trade-offs: Event Hubs schema registry is a separate service to run and secure; more tooling for a reference build.
3. **Unversioned JSON.** **Rejected.** Breaks consumers silently.

PII: option A, hash identifiers at the producer. Option B, hash in Fabric. Option A is chosen so raw personal identifiers never enter the pipeline.

## Decision

- Use **option 1**. The contract is `contracts/transaction.v1.schema.json` (draft 2020-12, `additionalProperties: false`). A breaking change means a new file `v2` and a new `schemaVersion` value. Additive changes need a contract test update.
- Fields: `transactionId` (GUID), `accountToken` (64-hex hash), `merchantId`, `amountMinor` (integer), `currency` (ISO 4217), `channel`, `status`, `countryCode`, `eventTimeUtc`, `schemaVersion`.
- Only synthetic data is generated (`SYN-ACC-` identifiers). No real customer, card (PAN) or bank data may be used. Card numbers are not in the schema.
- The `status` enum (APPROVED, DECLINED, PENDING, REVERSED) and the channel list are **assumptions** made for the reference and should be confirmed by the owner.

## Consequences

- Positive: explicit versioning; PII is hashed before it leaves the producer.
- Negative: the hash is deterministic, so it can be linked across events. For real use, a keyed hash (HMAC with a key in Key Vault) would be needed; this is **not implemented**.
- Negative: schema enforcement happens at the producer and in tests, not in the pipeline (see [ADR 0006](./0006-delivery-semantics.md)).

## Revisit when

- Real data is ever considered (a new ADR and a privacy review would be required first).
- A second schema version is needed, or the Event Hubs schema registry becomes necessary.
