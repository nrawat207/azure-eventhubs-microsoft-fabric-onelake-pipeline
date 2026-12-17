# ADR 0008: IaC split: Bicep and Fabric REST

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

The platform mixes Azure resources (Event Hubs, Container Apps, ACR, identity, monitoring, networking, Fabric capacity) with Fabric items (workspace, Eventhouse, KQL database, Lakehouse, connection, Eventstream). Deployments must be repeatable from Azure DevOps and safe to re-run.

## Options

1. **Bicep for Azure resources, Python scripts over the Fabric REST API for Fabric items.** Trade-offs: two tools; the scripts must be idempotent and handle long-running operations.
2. **Bicep only.** Trade-offs: Fabric workspace items are not covered by an ARM resource type we rely on here, so this is not feasible for the Fabric items.
3. **Terraform for everything.** Trade-offs: a new toolchain for the team and a Fabric provider that is outside this repository's standards.

## Decision

Use **option 1**:
- Bicep in `infra/` (`targetScope = 'resourceGroup'`). Lint and `build-params` run in the pipeline (`.azuredevops/templates/validate.yml`).
- `scripts/fabric/deploy_fabric.py` runs idempotently: it finds or creates each item, has a `--dry-run` mode, and writes IDs to an outputs file. Where an API step is not supported, the script checks for it and points to a runbook in `docs/runbooks/`.
- `scripts/assign_roles.sh` covers the Azure role assignment that needs the workspace identity object ID.

Fabric REST paths and payloads are **not verified** against live responses in this repository; they must be checked on Microsoft Learn before a real deploy (see PROGRESS.md, Unverified).

## Consequences

- Positive: each tool does what it is good at; the Fabric step is repeatable.
- Negative: ordering between the two tools matters (Bicep first, then Fabric, then role assignment). The azd hook and the pipeline encode this order.
- Negative: Python scripts need their own tests, and only dry-run and syntax checks have been run so far.

## Revisit when

- Fabric items gain a supported Bicep or ARM resource type.
- The team standardises on a single IaC tool.
