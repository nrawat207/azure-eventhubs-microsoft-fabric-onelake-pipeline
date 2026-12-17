---
name: dotnet-transaction-producer
description: Build the synthetic BFSI transaction producer, its tests and container. Use for src/ and tests/.
---
- Worker service with `EventHubBufferedProducerClient`; partition key = accountToken.
- Config: namespace FQDN, hub, target events/s, duration, seed, invalid-event percentage (default 0).
- Token-bucket rate control with backpressure; flush on shutdown.
- Metrics: sent, failed, batches, send latency.
- Emit a run summary (runId, count) for reconciliation.
- Tests use fakes; no live Azure in unit tests.
