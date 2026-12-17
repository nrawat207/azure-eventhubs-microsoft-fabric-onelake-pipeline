---
name: fabric-items-deploy
description: Create Fabric workspace, identity, Eventhouse, KQL database, Lakehouse, connection and Eventstream through REST. Use for scripts/fabric and fabric/.
---
## Order
workspace → assign capacity → provision workspace identity → role assignment (wait for propagation) → Eventhouse and KQL database → KQL scripts → Lakehouse → Event Hubs connection → Eventstream definition.
## Rules
- Base URL `https://api.fabric.microsoft.com/v1`. Read the current REST reference for each call; do not guess payloads.
- Eventstream definition: `eventstream.json`, base64 InlineBase64 part; sources, destinations, streams, operators. Keep a template with `{{placeholders}}`.
- The source needs a `dataConnectionId`. Workspace identity auth is preview: if the Connections API cannot create it, write the portal step in `docs/runbooks/create-eventhub-connection.md` and accept `--connection-id`.
- Check service principal support per API and list required tenant admin settings in the setup guide.
- Eventhouse destination uses a JSON ingestion mapping. Build dedup with a materialized view on transactionId.
