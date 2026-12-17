# ADR 0005: Identity: workspace identity (preview) and its fallback

- **Status:** Accepted, with a preview dependency
- **Date:** 2026-12-17

## Context

No secrets, keys or connection strings may appear in code, parameters, logs or pipelines. Event Hubs runs with `disableLocalAuth: true` (`infra/modules/eventhubs.bicep`, line 74), so SAS keys do not work. Three identities need access: the producer (Data Sender), the Fabric workspace identity that reads the hub (Data Receiver), and the pipeline or operator who deploys.

## Options

1. **Fabric workspace identity** for the Eventstream connection to Event Hubs. No credentials to store, role assigned to the identity. Trade-offs: preview at the time of writing; the Eventstream connection creation step is **not verified** against the live API.
2. **Service principal or user-owned Entra connection** created manually in the Eventstream UI. Trade-offs: a manual step, and a credential or user to own. Still no SAS key.
3. **Event Hubs SAS connection string** stored in Fabric. Trade-offs: a shared secret that breaks the Entra-only rule. **Rejected.**

Producer identity: a user-assigned managed identity with Azure Event Hubs Data Sender (`infra/modules/eventhubs.bicep`, `infra/modules/containerapp.bicep`). Pipeline identity: an Azure DevOps service connection named by the `AZURE_SERVICE_CONNECTION` variable. The owner creates it; workload identity federation is the recommended type, but the repo does not configure it.

## Decision

- Producer: user-assigned managed identity, Data Sender on the hub.
- Fabric: **option 1** (workspace identity, Data Receiver on the hub). Role assignment is done by `scripts/assign_roles.sh` once the identity exists, because Bicep cannot know its object ID on first deploy.
- **Fallback: option 2**, documented as a manual step in `docs/runbooks/create-eventhub-connection.md`. The deploy script takes `--eventhub-connection-id` so an owner-created connection can be used. SAS (option 3) is never used.

## Consequences

- Positive: no shared secrets; each role is scoped to the hub.
- Negative: the workspace identity path depends on a preview feature; the fallback requires a manual step, which the script cannot verify beyond checking that the ID is given.
- Operational: the Fabric admins list is a placeholder in `infra/env/*.bicepparam` and must be replaced by the owner before deploy.

## Revisit when

- Workspace identity support for Eventstream Event Hubs sources becomes generally available.
- An organisation policy blocks workspace identities.
