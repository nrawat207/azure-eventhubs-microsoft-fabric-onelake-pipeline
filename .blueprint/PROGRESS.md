# Progress
| ID | Status (TODO/DONE/BLOCKED) | Files | Check and result |
|---|---|---|---|
| T01 | DONE | LICENSE, .gitignore, contracts/transaction.v1.schema.json, contracts/samples/*.json, scripts/validate_contracts.py | `.venv\Scripts\python.exe scripts\validate_contracts.py` → passed (3 valid accepted, 1 invalid rejected) |
| T02 | DONE | scripts/verify.sh, .gitattributes (LF for *.sh/*.py/*.bicep/*.json/*.yml/*.kql) | `bash scripts/verify.sh` → exit 0; syntax + contract checks ran; Bicep and .NET SKIP (not yet present). Note: CRLF in scripts broke WSL bash, fixed via .gitattributes |
| T03 | DONE | infra/main.bicep, infra/modules/{monitoring,identity,registry,fabric-capacity,eventhubs,network,containerapp}.bicep, infra/env/{dev,uat,prod}.bicepparam | `az bicep build --file infra/main.bicep` → exit 0; `az bicep lint --file infra/main.bicep` → exit 0; `az bicep build-params` for dev, uat, prod → exit 0. Deploy NOT RUN (no Azure resources created). |
| T04 | DONE | src/Producer/** (Configuration, Domain, Messaging, Telemetry, Health, Workers, Program.cs, appsettings.json, Dockerfile), .dockerignore | `dotnet build src\Producer\Producer.csproj -warnaserror --no-restore` → 0 warnings, 0 errors. Docker image build NOT RUN. |
| T05 | DONE | tests/Producer.Tests/{Producer.Tests.csproj, TransactionGeneratorTests.cs, TokenBucketTests.cs} | `dotnet test tests\Producer.Tests\Producer.Tests.csproj` → Passed 10, Failed 0. Schema check uses JsonSchema.Net 9.7.3 against contracts/transaction.v1.schema.json. |
| T06 | DONE | fabric/kql/01_tables.kql, fabric/kql/02_dedup_view.kql, fabric/kql/03_onelake_availability.kql, fabric/notebooks/silver_transactions.py | Files reviewed against Learn: `.create-or-alter materialized-view ... on table` with `arg_max(eventTimeUtc, *)` (Learn example); `.alter table ... policy mirroring` (Learn mirroring policy page). `python -m py_compile` on the notebook → OK. KQL NOT RUN (no Eventhouse). Notebook NOT RUN (no Lakehouse). |
| T07 | DONE | scripts/fabric/deploy_fabric.py, fabric/eventstream/eventstream.template.json, scripts/assign_roles.sh, scripts/teardown.sh | `python -m py_compile scripts/fabric/deploy_fabric.py` → OK; `python scripts/fabric/deploy_fabric.py --dry-run` (no credentials) → exit 0, renders template and KQL statements; `bash scripts/assign_roles.sh ... --dry-run` → exit 0; `bash scripts/teardown.sh --resource-group rg --dry-run` → exit 0; teardown without `--yes` → exit 2; template JSON parses. Live Fabric deploy NOT RUN (no Fabric capacity or identity). |
| T08 | DONE | .azuredevops/azure-pipelines.yml, .azuredevops/templates/validate.yml, .azuredevops/templates/deploy-environment.yml | YAML parses (PyYAML, all 3 files); every referenced script, bicepparam and Dockerfile path exists except tests/e2e/reconcile.py (T10). Pipeline NOT RUN (no Azure DevOps project or service connection). Design: one deployment job per env so each Environment approval is one prompt; infra deploys before the ACR build, then the app is pointed at the new image. |
| T09 | DONE | azure.yaml, infra/main.bicepparam, scripts/azd-postprovision.sh | Referenced paths exist (src/Producer, Dockerfile, infra, main.bicep, main.bicepparam, deploy_fabric.py, assign_roles.sh). YAML parses. azd-postprovision.sh passes `bash -n`. `az bicep build-params` on infra/main.bicepparam passes (offline). `azd up` NOT RUN (creates real Azure resources; needs owner approval). azd `resourceName` is set explicitly because main.bicep has no `azd-service-name` tag. |
| T10 | DONE | tests/e2e/reconcile.py | py_compile passes; `--help` exits 0; offline check of evaluate() and build_query() with a fake Kusto payload passed. Live run NOT RUN (needs a running Eventhouse with data). Reports stored rows, distinct transactionId, duplicates, p95 ingest latency (eventTimeUtc to ingestion_time()) and, when `--sent` is given, missing events. Pipeline smoke step does not pass `--sent`. |
| T11 | DONE | docs/adr/0001-ingestion-path.md … 0011-capacity-and-cost.md | Check: every ADR has Context, Options (2+ with trade-offs), Decision, Consequences and Revisit when (grep: 5 headings in each of 11 files). Relative ADR cross-links point to existing files. Facts checked against infra/, src/Producer, fabric/ and .azuredevops/. No price figures. Docs-only: no build or test run needed. |
| T12 | DONE | docs/architecture.md, docs/security.md, docs/finops.md, docs/operations.md, docs/setup-guide.md, docs/runbooks/create-eventhub-connection.md, docs/runbooks/teardown.md | Check: every relative link in docs/** points to an existing file (grep + glob), and `#health-checks` matches the heading in docs/operations.md. Mermaid flowchart in docs/architecture.md reviewed by eye (quoted labels, no rendering run). No price figures and no compliance claims (grep). Commands in docs were checked against scripts/ and infra/ (fixes: --namespace takes the name, `--template-file` with `.bicepparam`, teardown runs `az group delete --no-wait`). Mermaid rendering NOT RUN. Commands in docs NOT RUN. |
| T13 | DONE | README.md | Check: every path in README exists (scripts/teardown.sh, tests/e2e/reconcile.py, docs/*, infra/env/, .azuredevops/azure-pipelines.yml, contracts/, src/, fabric/, scripts/). Teardown command fixed to the real flags (`--resource-group`, `--workspace-name`, `--yes`; the `--env` flag does not exist). Service-connection wording matches ADR 0005. Section 3 cost figures replaced with sizing targets (owner chose this). Validation table shows what ran (Bicep build/lint, 10 unit tests, contract validation, Fabric dry run) and what did not (dev deploy, pipeline, load test). |
| T14 | TODO | | |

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
- Fabric REST endpoints (workspaces, assignToCapacity, provisionIdentity, eventhouses, kqlDatabases, lakehouses, eventstreams, connections) are not yet verified.
- KQL: `.create-or-alter table ... ingestion json mapping` is not fetched from Learn (the Learn mapping-commands page returned 404); syntax is from memory. Materialized view and `.alter table policy mirroring` are verified.
- Silver notebook assumes bronze_transactions has the contract column names. The Eventstream Lakehouse destination's column layout is not verified.
- T07 (Fabric REST, verified on Learn): provisionIdentity, eventstreams with InlineBase64 parts, assignToCapacity, DELETE workspace, eventhouses, items (Lakehouse). Not verified: Eventhouse destination property names in eventstream.template.json (the template's shape is a best guess); the `items?type=` filter; KQL database path (`/workspaces/{id}/kqlDatabases`, the page's exact path was not confirmed) and GET response `properties.queryServiceUri`; Kusto token scope `https://kusto.kusto.windows.net/.default`; the LRO `/result` suffix; `updateDefinition` path; provisionIdentity response field `servicePrincipalId`.
- T07 Event Hubs role name "Azure Event Hubs Data Receiver" is used by name in assign_roles.sh, so no GUID is needed.
- T08 (Azure DevOps, not checked on Learn): task majors AzureCLI@2, UsePythonVersion@0, UseDotNet@2; `ubuntu-24.04` image label; `az bicep install --version v0.46.1`; `az deployment group what-if --parameters <file>.bicepparam` without `--template-file`; `az containerapp replica list`; `az acr build`; `##vso[task.setvariable]` output variables.
- T08 Container Apps CLI extension is not pinned. The hosted image's version is used.
- T09 azd (Learn-verified schema for azure.yaml fields): `hooks.shell: sh` on Windows needs a POSIX shell on PATH (Git Bash or WSL); not verified here. azd uses `infra/main.bicepparam` automatically and `readEnvironmentVariable` works in it (web search, not run). `docker.context: ../..` is relative to the service path; not run.
- T10 Kusto REST v1 `/v1/rest/query` response shape (`Tables`, `PrimaryResult`), `ingestion_time()` and `datetime_diff('millisecond', ...)` in KQL, and the Kusto token scope for a Fabric Eventhouse: not checked on Learn in this session.
- T08 Azure Pipelines macros: `$(...)` shell substitution inside inline scripts should be safe because it only expands defined variable names. Not run.

- T11 ADRs (Learn not checked): Event Hubs Standard per-TU limits and Geo-DR availability (ADR 0002, 0010); OneLake availability latency 5–180 min (ADR 0004); workspace identity is preview (ADR 0005); Eventstream Eventhouse destination is preview (ADR 0001). ADR status is "Accepted"; owner may prefer "Proposed".

- T12 Fabric portal UI labels in docs/runbooks/create-eventhub-connection.md are from memory, not checked in the portal.
- T12 Mermaid diagram in docs/architecture.md not rendered.
- Event Hubs consumer-lag alert: Event Hubs has no native consumer-lag metric, so it is not implemented.
- UAT sizing: not in SPEC; set to 2 TU, auto-inflate to 4, 8 partitions, F2 as an assumption.
- Fabric capacity admins: placeholder UPNs in infra/env/*.bicepparam must be replaced.
- Status enum (APPROVED|DECLINED|PENDING|REVERSED) and amountMinor minimum of 0 are assumptions in the contract.
