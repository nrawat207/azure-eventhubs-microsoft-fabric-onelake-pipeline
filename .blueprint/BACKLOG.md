# Backlog (work top to bottom)
| ID | Task | Depends | Acceptance check |
|---|---|---|---|
| T01 | Skeleton, .gitignore, LICENSE (ask nothing; default MIT), contract schema, sample events | - | JSON schema validates the samples |
| T02 | `scripts/verify.sh`: runs every local check below, fails on first error, reports skipped tools | T01 | `bash -n` passes |
| T03 | Bicep modules, main.bicep, dev/uat/prod params | T01 | `az bicep build` and `az bicep lint` clean |
| T04 | .NET 10 producer: config, buffered send, rate control, retries, OpenTelemetry, health, Dockerfile | T01 | `dotnet build -warnaserror` |
| T05 | Unit tests: schema conformance, partition key, rate limiter, no PII | T04 | `dotnet test` |
| T06 | KQL tables, mappings, dedup view, OneLake availability; silver notebook | T01 | files reviewed against docs; idempotent commands |
| T07 | Fabric deploy script with `--dry-run`, Eventstream definition template, role script, teardown | T03,T06 | `python -m py_compile`; dry run prints the plan with no credentials |
| T08 | Azure DevOps multi-stage pipeline: validate, what-if, infra, roles, image, fabric, smoke; approvals for uat/prod | T03,T04,T07 | YAML parses |
| T09 | `azure.yaml` with hooks so `azd up` runs the same scripts | T07 | references existing paths |
| T10 | End-to-end reconcile test: sent vs stored distinct count, duplicates, p95 latency | T07 | py_compile; live run is NOT RUN without Azure |
| T11 | ADRs 0001-0011 | T03,T07 | each has context, options, decision, consequences |
| T12 | docs/ and runbooks, including step-by-step setup guide | T08,T11 | relative links resolve |
| T13 | Reconcile README with the code; update Validation Status | all | every path and command in README exists |
| T14 | Review pass with the `blueprint-reviewer` agent; fix findings | T13 | `scripts/verify.sh` exits 0 |
