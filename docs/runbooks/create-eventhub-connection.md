# Runbook: create the Event Hubs connection (manual fallback)

Use this runbook only when the Fabric REST API does not let the deploy script create the Event Hubs connection with workspace identity. This is the fallback in [ADR 0005](../adr/0005-identity.md). It is a manual step, so record who did it and when.

**Status:** not run in this repository. The Fabric portal labels below are from memory and may differ. Confirm them in your tenant before you rely on this runbook.

## Before you start

- You need the workspace created by [deploy_fabric.py](../../scripts/fabric/deploy_fabric.py).
- You need a Fabric role that can create connections.
- You need `eventHubsNamespaceFqdn` and `eventHubName` from the Bicep deployment outputs.
- The Event Hubs namespace must already grant the identity Azure Event Hubs Data Receiver. [scripts/assign_roles.sh](../../scripts/assign_roles.sh) does this.

## Steps

1. Sign in to the Fabric portal and open **Settings** > **Manage connections and gateways**.
2. Select **New** > **Cloud** connection, then choose the **Azure Event Hubs** connector.
3. Enter:
   - **Namespace (FQDN):** the `eventHubsNamespaceFqdn` output, for example `ns.servicebus.windows.net`.
   - **Event hub name:** the `eventHubName` output.
4. For **Authentication**, choose **Organizational account** (Microsoft Entra ID). Do not use a shared access key.
5. Select **Create**.

**Expected result:** the connection appears in the list with status **Connected**.

6. Open the connection's settings. Copy the connection ID from the URL or the connection details.

**Expected result:** a GUID-like ID that you can pass to the deploy script.

7. Re-run the Fabric deploy script with the ID:

```bash
python scripts/fabric/deploy_fabric.py --capacity-id "<capacity-guid>" --eventhub-connection-id "<connection-id>" --outputs fabric-outputs.json
```

**Expected result:** the Eventstream is created or updated, and the output file contains the item IDs. It contains no secret values.

## Verify

Open the Eventstream in the workspace. Its source should show the Event Hubs connection in **Running** or **Active** state. Send a few events with the producer and check that rows appear in `raw_transactions`.

## Rollback

Delete the connection in **Manage connections and gateways**. Delete the Eventstream from the workspace if it points at the removed connection.
