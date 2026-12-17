# Runbook: tear down an environment

Use this runbook to delete the Fabric workspace and the Azure resource group for an environment you no longer need. Teardown is destructive. Confirm the names first.

## Before you start

- Confirm the environment. Dev is the usual target. Do not tear down uat or prod without owner approval.
- The capacity itself is not deleted by this step.

## Steps

1. Preview the plan. This makes no changes:

```bash
bash scripts/teardown.sh --resource-group rg-bfsitxn-dev --workspace-name bfsi-pipeline --dry-run
```

**Expected result:** exit code 0, and the plan lists the workspace and the resource group.

2. Run the teardown with confirmation:

```bash
bash scripts/teardown.sh --resource-group rg-bfsitxn-dev --workspace-name bfsi-pipeline --yes
```

**Expected result:** exit code 0. The Fabric workspace is deleted first. The resource group delete is started with `--no-wait`, so it continues in the background for several minutes.

3. Without `--yes`, the script exits with code 2 and deletes nothing.

## Verify

```bash
az group exists --name rg-bfsitxn-dev
```

**Expected result:** `false` once the background delete finishes. Poll again after a few minutes if it still shows `true`.

In the Fabric portal, the workspace `bfsi-pipeline` no longer appears in the workspace list.

## Notes

- Deleting the resource group also removes Event Hubs, Container Apps, ACR, and monitoring resources in it.
- Fabric capacity is paused or left as is. Pausing it is a separate step that stops charges. See [finops](../finops.md).
- The Fabric workspace is deleted through the REST API. If the API call fails, delete it manually in the portal and record that in `.blueprint/PROGRESS.md`.
