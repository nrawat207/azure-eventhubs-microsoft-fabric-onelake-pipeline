# ADR 0004: Hot and analytics stores: Eventhouse and Lakehouse

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

The workload has two consumers with different needs. Operations need fresh, queryable transactions within seconds to minutes. Analysts need a durable, open-format table they can join with other data. The spec asks for both.

## Options

1. **Eventhouse (KQL database) only.** Fast ad hoc queries. Trade-offs: data lives in a Kusto store, so other engines cannot read it directly.
2. **Lakehouse Delta table only.** Open format, Spark and SQL access. Trade-offs: written through the Eventstream Lakehouse destination, so freshness depends on that path and is not a hot store.
3. **Both, with OneLake availability on the Eventhouse table.** The KQL table is also exposed as Delta in OneLake, and the Lakehouse holds `bronze_transactions` and `silver_transactions`. Trade-offs: two copies of the data and two places to check.

## Decision

Use **option 3**:
- Eventhouse table `raw_transactions` with a dedup view `transactions_dedup` (`fabric/kql/01_tables.kql`, `fabric/kql/02_dedup_view.kql`) and OneLake availability (`fabric/kql/03_onelake_availability.kql`).
- Lakehouse Delta table `bronze_transactions` from the Eventstream, then `silver_transactions` built by MERGE in `fabric/notebooks/silver_transactions.py`.

OneLake availability is a KQL table policy, and its latency is set by the service (documented range 5 to 180 minutes; **to be verified** on Learn). It is therefore not a hot path.

## Consequences

- Positive: the hot path answers in KQL; analytics uses Delta; both sit in one workspace.
- Negative: duplicate storage and cost; two schemas to keep aligned (the KQL table mirrors the contract, and the bronze columns come from the Eventstream mapping, which is **unverified**).
- Negative: OneLake availability adds delay, so the analytics copy is always behind the hot path.

## Revisit when

- OneLake availability or the Eventstream Lakehouse destination changes its latency or schema behaviour.
- A single store can serve both needs at the required latency.
