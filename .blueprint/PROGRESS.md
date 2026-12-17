# Progress
| ID | Status (TODO/DONE/BLOCKED) | Files | Check and result |
|---|---|---|---|
| T01 | DONE | LICENSE, .gitignore, contracts/transaction.v1.schema.json, contracts/samples/*.json, scripts/validate_contracts.py | `.venv\Scripts\python.exe scripts\validate_contracts.py` → passed (3 valid accepted, 1 invalid rejected) |
| T02 | DONE | scripts/verify.sh, .gitattributes (LF for *.sh/*.py/*.bicep/*.json/*.yml/*.kql) | `bash scripts/verify.sh` → exit 0; syntax + contract checks ran; Bicep and .NET SKIP (not yet present). Note: CRLF in scripts broke WSL bash, fixed via .gitattributes |
| T03 | DONE | infra/main.bicep, infra/modules/{monitoring,identity,registry,fabric-capacity,eventhubs,network,containerapp}.bicep, infra/env/{dev,uat,prod}.bicepparam | `az bicep build --file infra/main.bicep` → exit 0; `az bicep lint --file infra/main.bicep` → exit 0; `az bicep build-params` for dev, uat, prod → exit 0. Deploy NOT RUN (no Azure resources created). |
| T04 | DONE | src/Producer/** (Configuration, Domain, Messaging, Telemetry, Health, Workers, Program.cs, appsettings.json, Dockerfile), .dockerignore | `dotnet build src\Producer\Producer.csproj -warnaserror --no-restore` → 0 warnings, 0 errors. Docker image build NOT RUN. |
| T05 | DONE | tests/Producer.Tests/{Producer.Tests.csproj, TransactionGeneratorTests.cs, TokenBucketTests.cs} | `dotnet test tests\Producer.Tests\Producer.Tests.csproj` → Passed 10, Failed 0. Schema check uses JsonSchema.Net 9.7.3 against contracts/transaction.v1.schema.json. |
| T06-T14 | TODO | | |

## Toolchain
| Tool | Version / state |
|---|---|
| git | present |
| dotnet | 10.0.402 SDK |
| az CLI | present; `az bicep` 0.46.1 (0.50.24 available, not upgraded) |
| Python | 3.12.10 (repo-local `.venv`, git-ignored, jsonschema) |
| docker | present; daemon state checked before use |
| bash | WSL |

## Unverified
- Verified on Microsoft Learn: Microsoft.EventHub/namespaces 2026-01-01 (stable); Microsoft.Fabric/capacities 2023-11-01 (stable); Microsoft.App/containerApps 2025-07-01 (stable).
- Not yet verified on Learn: Microsoft.ContainerRegistry/registries 2023-07-01; Microsoft.OperationalInsights/workspaces 2023-09-01; Microsoft.ManagedIdentity/userAssignedIdentities 2023-01-31; Microsoft.Authorization/roleAssignments 2022-04-01; Microsoft.Network 2024-05-01 and 2020-06-01; Microsoft.Insights/metricAlerts 2018-03-01; diagnosticSettings 2021-05-01-preview.
- Role definition GUIDs (Event Hubs Data Sender/Receiver, AcrPull) are taken from memory and need checking on Learn.
- Dockerfile base image tags (sdk:10.0, aspnet:10.0) and the `$APP_UID` non-root user are not verified on Microsoft Learn or Docker Hub.
- Fabric REST endpoints (workspaces, assignToCapacity, provisionIdentity, eventhouses, kqlDatabases, lakehouses, eventstreams, connections) are not yet verified. KQL OneLake availability syntax is not verified.

## Needs owner input
- Event Hubs consumer-lag alert: Event Hubs has no native consumer-lag metric, so it is not implemented.
- UAT sizing: not in SPEC; set to 2 TU, auto-inflate to 4, 8 partitions, F2 as an assumption.
- Fabric capacity admins: placeholder UPNs in infra/env/*.bicepparam must be replaced.
- Status enum (APPROVED|DECLINED|PENDING|REVERSED) and amountMinor minimum of 0 are assumptions in the contract.
