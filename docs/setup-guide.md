# Setup guide

This guide takes you from a clean checkout to a deployed dev environment. Each step states the expected result. Nothing here creates Azure or Fabric resources until you run a deploy command.

## 1. Prerequisites

| Tool | Check | Expected result |
|---|---|---|
| Git | `git --version` | A version number. |
| Azure CLI with Bicep | `az version` and `az bicep version` | Bicep 0.46.1 or later. |
| .NET 10 SDK | `dotnet --version` | `10.0.x`. |
| Python 3.12 or later | `python --version` | `Python 3.12.x`. |
| Docker | `docker info` | Server information. Needed only for a local image build. |
| azd (optional) | `azd version` | A version number. |
| Bash | `bash --version` | On Windows, use Git Bash or WSL. |

You also need:

- An Azure subscription where you hold **Owner** or **User Access Administrator**. Role assignment needs one of these.
- A Microsoft Fabric capacity (F2 for dev). Note its GUID.
- Fabric admin rights for the capacity, and the UPN of the admin account.

## 2. Get the code and run the local checks

```bash
git clone https://github.com/nrawat207/azure-eventhubs-microsoft-fabric-onelake-pipeline.git
cd azure-eventhubs-microsoft-fabric-onelake-pipeline
bash scripts/verify.sh
```

Expected result: exit code 0. Each tool that is not installed is reported as skipped. Skipped checks are not passes.

## 3. Sign in

```bash
az login
az account set --subscription "<subscription-id>"
```

Expected result: the subscription is shown as the default.

## 4. Set the environment values

Replace the placeholders in [infra/env/dev.bicepparam](../infra/env/dev.bicepparam) with real values:

- `fabricAdmins`: the admin UPN for the Fabric capacity.
- `fabricPrincipalId`: leave empty on the first deploy. The role script runs after the workspace identity exists.

For the azd path, set the same admin UPN as an environment variable:

```bash
export FABRIC_ADMIN_UPN="<admin-upn>"
export FABRIC_CAPACITY_ID="<capacity-guid>"
```

Expected result: `az bicep build-params --file infra/main.bicepparam` exits 0 offline.

## 5. Check the Bicep

```bash
az bicep build --file infra/main.bicep
az bicep lint --file infra/main.bicep
```

Expected result: both exit 0 with no errors.

## 6. Preview the Azure deployment

```bash
az group create --name rg-bfsitxn-dev --location <region>
az deployment group what-if --resource-group rg-bfsitxn-dev --template-file infra/main.bicep --parameters infra/env/dev.bicepparam
```

Expected result: a list of resources to create, with no deletions. This step does not change anything. Review it before going on.

## 7. Deploy the Azure resources

This step creates real resources and may cost money. Get owner approval first.

```bash
az deployment group create --resource-group rg-bfsitxn-dev --template-file infra/main.bicep --parameters infra/env/dev.bicepparam
```

Expected result: `provisioningState` is `Succeeded`. Note the outputs: `eventHubsNamespaceFqdn`, `eventHubName`, `fabricConsumerGroup`, `registryLoginServer`, `producerAppName`, and `producerPrincipalId`.

## 8. Build and point the producer at the new image

```bash
az acr build --registry <acr-name> --image bfsi-producer:dev --file src/Producer/Dockerfile .
az containerapp update --name <producerAppName> --resource-group rg-bfsitxn-dev --image <registryLoginServer>/bfsi-producer:dev
```

Expected result: the update succeeds, and a replica reaches `Running`.

## 9. Create the Fabric items

```bash
python scripts/fabric/deploy_fabric.py --dry-run
python scripts/fabric/deploy_fabric.py --capacity-id "<capacity-guid>" --outputs fabric-outputs.json
```

Expected result: the dry run prints the plan with no credentials. The real run creates the workspace, the Eventhouse, the KQL database and tables, the Lakehouse, and the Eventstream when `--eventhub-connection-id` is set. Item IDs are written to `fabric-outputs.json` with no secrets.

If the script reports that an Event Hubs connection is needed, follow [create-eventhub-connection](./runbooks/create-eventhub-connection.md), then re-run with `--eventhub-connection-id`.

## 10. Assign the Event Hubs roles

```bash
bash scripts/assign_roles.sh --resource-group rg-bfsitxn-dev --namespace <namespace-name> --principal-id <workspaceIdentityObjectId> --dry-run
bash scripts/assign_roles.sh --resource-group rg-bfsitxn-dev --namespace <namespace-name> --principal-id <workspaceIdentityObjectId>
```

`<namespace-name>` is the part of `eventHubsNamespaceFqdn` before `.servicebus.windows.net`.

Expected result: the dry run prints the role assignment. The real run assigns Azure Event Hubs Data Receiver to the workspace identity. Role propagation can take several minutes.

## 11. Run the producer and check the data

Start the producer replica (set `producerMinReplicas` to 1 for the run), then wait about 10 minutes. Run the reconcile check from [operations](./operations.md#health-checks).

Expected result: exit code 0.

## 12. Stop the dev environment

Set `producerMinReplicas` back to 0, or delete the dev resource group with [teardown](./runbooks/teardown.md) when you no longer need it.

## Using the Azure DevOps pipeline

The pipeline in [.azuredevops/azure-pipelines.yml](../.azuredevops/azure-pipelines.yml) runs the same steps. Before you use it, create these in Azure DevOps:

- A service connection, named by the `AZURE_SERVICE_CONNECTION` variable.
- One variable group per environment: `bfsi-dev`, `bfsi-uat`, `bfsi-prod`. Each holds these variable **names** (set the values in Azure DevOps, not in the repo): `AZURE_SERVICE_CONNECTION`, `RESOURCE_GROUP`, `LOCATION`, `FABRIC_CAPACITY_ID`. Optional: `EVENTHUB_CONNECTION_ID`, `RUN_RECONCILE`.
- An Environment named `bfsi-<env>` for each environment. Add approvals to uat and prod.

Expected result: a run from `main` passes the validate stage, then deploys dev. uat and prod wait for approval.

## Azure Developer CLI (optional)

```bash
azd auth login
azd up
```

Expected result: the same infrastructure and Fabric steps run through the hooks in [azure.yaml](../azure.yaml). `azd up` creates real resources, so run it only with owner approval. On Windows, the hooks use `sh`, so run azd from Git Bash or WSL. This path has not been run in this repository.

## Known open items

- Replace the Fabric admin placeholder before a real deploy. A placeholder makes the Fabric step fail.
- The Eventstream Eventhouse destination and the workspace identity are preview features.
- Load test results are not available. The targets in the [README](../README.md) are to be measured.
