# Operations

This document covers day-to-day operation: health checks, what to watch, and how to recover. Each step states its expected result.

## Health checks

| What | How | Expected result |
|---|---|---|
| Producer replica running | `az containerapp replica list --name <producerApp> --resource-group <rg>` | At least one replica in `Running` state. |
| Producer logs | `az containerapp logs show --name <producerApp> --resource-group <rg> --follow` | Periodic lines with event counts and no repeated errors. |
| Producer run summary | Look for the `eventsSent` value written when the producer stops. | Non-zero, and close to the expected count for the run. |
| End-to-end reconcile | See the command below. | Exit code 0. |

```bash
python tests/e2e/reconcile.py --kql-uri "<queryServiceUri>" --database bfsi_transactions --minutes 10 --sent <eventsSent>
```

Expected result: exit code 0, distinct count equal to stored rows, duplicates reported, and p95 ingest latency printed. Exit code 1 means a check failed. Exit code 2 means the query or setup failed. Without `--sent`, the sent-versus-stored check prints `NOT PROVIDED`, which is not a pass.

## Metrics and alerts

The infrastructure creates alerts for throttled requests and ServerBusy errors, and sends diagnostics to Log Analytics. An alert on consumer lag is not implemented. Check these signals first:

- **Event Hubs throttled requests.** Rising values mean the TU is too low or auto-inflate is capped. Raise `throughputUnits` or `maxThroughputUnits` in the environment parameter file, then redeploy.
- **Event Hubs server errors.** Investigate with Log Analytics.
- **Incoming versus outgoing messages.** A growing gap means Fabric is reading slower than the producer writes.
- **Producer counters.** `producer.events.sent` and `producer.events.failed` are emitted through OpenTelemetry. Failed batches are counted, not resent.
- **Fabric capacity.** Use the Capacity Metrics app to check CU use and throttling.

## Common issues

| Symptom | Likely cause | What to do |
|---|---|---|
| Producer replica not starting | Image pointer still at the placeholder image | Re-run the pipeline. The `containerapp update` step sets the ACR image after each infra deploy. |
| Producer gets `401` or authorization errors | Managed identity lacks Data Sender role | Check the role assignment on the hub. Re-run the Bicep deploy. |
| No rows in the KQL table | Eventstream not running, or the Fabric identity lacks Data Receiver | Check the Eventstream status in the workspace. Run [scripts/assign_roles.sh](../scripts/assign_roles.sh) with `--dry-run` first, then without it. |
| Duplicate rows in the KQL table | At-least-once delivery | Query `transactions_dedup`, not `raw_transactions`. See [ADR 0006](./adr/0006-delivery-semantics.md). |
| Invalid events in bronze | Producer sends contract violations on purpose when `InvalidEventPercentage` is set | Check the setting in [src/Producer/appsettings.json](../src/Producer/appsettings.json). Poison events are not quarantined. |
| Deploy script fails on a placeholder | `FABRIC_ADMIN_UPN` or `fabricAdmins` still holds the placeholder | Replace the placeholder with a real admin UPN. |

## Routine tasks

- **Deploy to an environment.** Run the pipeline from `main`. Approve the Environment gate for uat and prod.
- **Run local checks.** Run `bash scripts/verify.sh`. Expected result: exit code 0, and each skipped tool is reported.
- **Rotate nothing.** The design has no keys to rotate. If one is added, record the rotation procedure here.
- **Tear down dev.** Run `bash scripts/teardown.sh --resource-group <rg> --workspace-name <name> --yes`. See [teardown](./runbooks/teardown.md).

## Recovery

- **Replay.** Events are kept in Event Hubs for the configured retention (1 day in dev). Replay within that window by reading from an earlier offset. Beyond retention, recover from the Lakehouse.
- **Region loss.** This is a single-region design with no geo-DR. See [ADR 0010](./adr/0010-resilience-replay-dr.md).
- **Bad deploy.** Redeploy the last good commit from `main`. Bicep and the Fabric scripts are idempotent.
