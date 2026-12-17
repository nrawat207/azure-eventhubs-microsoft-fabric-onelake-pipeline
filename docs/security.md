# Security

This document describes the security controls the code in this repository implements, and what it does not cover. It is not a compliance attestation.

## Controls implemented

| Area | Control | Where |
|---|---|---|
| Authentication | Entra ID only. Event Hubs has `disableLocalAuth: true`. No SAS keys or connection strings are created or stored. | [infra/modules/eventhubs.bicep](../infra/modules/eventhubs.bicep) |
| Transport | TLS 1.2 minimum on Event Hubs. | [infra/modules/eventhubs.bicep](../infra/modules/eventhubs.bicep) |
| Producer identity | User-assigned managed identity with Azure Event Hubs Data Sender on the hub. The identity is also granted AcrPull on the registry. | [infra/modules/eventhubs.bicep](../infra/modules/eventhubs.bicep), [infra/modules/registry.bicep](../infra/modules/registry.bicep) |
| Fabric identity | Fabric workspace identity with Azure Event Hubs Data Receiver on the hub. Assigned by [scripts/assign_roles.sh](../scripts/assign_roles.sh). | [scripts/assign_roles.sh](../scripts/assign_roles.sh) |
| Pipeline identity | Azure DevOps service connection, named by the `AZURE_SERVICE_CONNECTION` variable. | [.azuredevops/templates/deploy-environment.yml](../.azuredevops/templates/deploy-environment.yml) |
| Secrets | No secret values in code, parameters, pipelines, or logs. Scripts write IDs only (`--outputs`). | [scripts/fabric/deploy_fabric.py](../scripts/fabric/deploy_fabric.py) |
| Data | Synthetic data only. `accountToken` is a SHA-256 hash of a synthetic identifier. No card numbers (PAN) and no real customer data. | [src/Producer/Domain/TransactionGenerator.cs](../src/Producer/Domain/TransactionGenerator.cs), [ADR 0009](./adr/0009-schema-and-pii.md) |
| Container | Non-root user in the producer image (see the Dockerfile). Image is pulled from the owner's ACR. | [src/Producer/Dockerfile](../src/Producer/Dockerfile) |
| Destructive actions | Teardown refuses to run without `--yes`. | [scripts/teardown.sh](../scripts/teardown.sh), [scripts/fabric/deploy_fabric.py](../scripts/fabric/deploy_fabric.py) |
| Deploy gates | Deployment runs only from `main`. Each environment uses an Azure DevOps Environment, so approvals can be required for uat and prod. | [.azuredevops/azure-pipelines.yml](../.azuredevops/azure-pipelines.yml) |
| Observability | Diagnostics to Log Analytics. Alerts for throttled requests and ServerBusy errors. | [infra/modules/monitoring.bicep](../infra/modules/monitoring.bicep) |

## Optional: private networking

Setting `enablePrivateNetworking = true` adds a VNet, private endpoints, and private DNS. Eventstream then needs a streaming virtual network data gateway. This path is **not tested** in this repository. See [ADR 0007](./adr/0007-network-isolation.md).

## Known gaps

- **Poison events are not quarantined.** The silver notebook removes duplicates but does not validate the contract. Invalid events reach bronze. See [ADR 0006](./adr/0006-delivery-semantics.md).
- **No Key Vault.** No secret exists in the design, so none is created. Add Key Vault if a real secret is introduced.
- **No penetration test, threat model review, or compliance certification** has been done.
- **Fabric workspace identity is in preview.** A manual fallback is documented in [create-eventhub-connection](./runbooks/create-eventhub-connection.md).

## Reporting

Report security issues privately to the repository owner. Do not open a public issue with exploit details.
