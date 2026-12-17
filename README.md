# Real-Time BFSI Transaction Ingestion: Azure Event Hubs → Microsoft Fabric OneLake

![.NET 10](https://img.shields.io/badge/.NET-10.0-512BD4)
![IaC](https://img.shields.io/badge/IaC-Bicep-0078D4)
![CI/CD](https://img.shields.io/badge/CI%2FCD-Azure%20DevOps-0078D7)
![Fabric](https://img.shields.io/badge/Microsoft-Fabric-117865)
![Security](https://img.shields.io/badge/Auth-Entra%20ID%20only-success)

> **Executive Summary:** A reference architecture that streams banking and payment transactions from Azure Event Hubs into Microsoft Fabric OneLake, so fraud, operations and finance teams can query them in near real time. It is deployed with Bicep and Azure DevOps and designed for 5,000 events/s (a load-test target).

---

## 1. Business Problem & Use Cases

* **The Challenge:** Batch ETL leaves fraud and operations teams hours behind, data is copied across several stores, and streaming credentials are often shared keys.
* **Ideal For:** Banks, payment providers, FinTech and insurance platforms modernising transaction analytics.
* **Use Cases:** Fraud signal monitoring, payment channel health, intraday reconciliation, audit and replay.
* **Key Outcomes (design goals):**
   * **No stored secrets:** Entra ID with managed identity and Fabric workspace identity.
   * **One copy for analytics:** Eventhouse and Lakehouse data available in OneLake.
   * **Repeatable environments:** Parameterised Dev, UAT and Prod.
   * **Auditable decisions:** Architecture Decision Records for every major choice.

---

## 2. Solution Architecture

```mermaid
flowchart LR
P[Transaction Producer<br/>.NET 10 on Container Apps] -->|Managed Identity| EH[Azure Event Hubs]
EH -->|Workspace Identity| ES[Fabric Eventstream]
ES --> KQL[(Eventhouse<br/>hot path)]
ES --> LH[(Lakehouse<br/>bronze Delta)]
LH --> S[(silver<br/>deduplicated)]
KQL -.-> OL[(OneLake)]
S -.-> OL
OL --> BI[Power BI / Data Science]
EH -.-> MON[Azure Monitor]
P -.-> MON
```

### Architecture Decision Highlights

* **Ingestion:** Fabric Eventstream instead of a custom consumer, to reduce code to operate.
* **Stores:** Eventhouse for low-latency queries; Lakehouse for history and analytics.
* **Delivery:** At-least-once with deduplication on `transactionId`.
* **Identity:** Event Hubs local authentication disabled. Eventstream workspace identity is a **preview** feature; review before production use.
* **Networking:** Optional private endpoints; Eventstream then needs a streaming virtual network data gateway.

All decisions: [`docs/adr/`](docs/adr/)

---

## 3. Cost and Sizing (FinOps)

This repository does not publish price figures. Cost depends on the Fabric capacity SKU and hours, Event Hubs throughput units, Container App replicas, Log Analytics ingestion and retention, and OneLake storage. Sizing per environment is set in [`infra/env/`](infra/env/):

| Environment | Fabric capacity | Event Hubs | Partitions | Producer |
| :--- | :--- | :--- | :--- | :--- |
| **Dev / Sandbox** | F2 | Standard, 1 TU | 4 | Scales to zero |
| **UAT** | F2 (assumption) | Standard, 2 TU, auto-inflate to 4 | 8 (assumption) | Set in `uat.bicepparam` |
| **Production (Baseline)** | F8 | Standard, 5 TU, auto-inflate to 10 | 32 | Set in `prod.bicepparam` |

Get prices from the [Azure Pricing Calculator](https://azure.microsoft.com/pricing/calculator/). Pausing Fabric capacity stops its charges and also stops ingestion. See [`docs/finops.md`](docs/finops.md) and [ADR 0011](docs/adr/0011-capacity-and-cost.md).

---

## 4. Quickstart Deployment

### Prerequisites

* Azure subscription: `Contributor` plus `User Access Administrator`
* Microsoft Fabric enabled in the tenant; rights to create workspaces; capacity admin
* Azure DevOps project with an Azure service connection, named by the `AZURE_SERVICE_CONNECTION` variable (workload identity federation is recommended)
* Azure CLI, Azure Developer CLI (`azd`), .NET 10 SDK, Python 3 (3.12 used in development), Git

### Option A: One command
```bash
git clone https://github.com/<your-username>/azure-eventhubs-microsoft-fabric-onelake-pipeline.git
cd azure-eventhubs-microsoft-fabric-onelake-pipeline
az login
azd auth login
azd env new dev
azd env set FABRIC_CAPACITY_ID <capacity-guid>        # Fabric capacity object ID (from the Fabric admin portal)
azd env set FABRIC_ADMIN_UPN <admin-upn>
azd up
```
Set `FABRIC_CAPACITY_ID` and `FABRIC_ADMIN_UPN` before `azd up`. The post-provision hook fails without them.
Some Fabric steps may need a one-time portal action; see [`docs/runbooks/`](docs/runbooks/).

### Option B: Azure DevOps
1. Import the repository into Azure Repos, or connect it from GitHub.
2. Create the service connection and the `dev`, `uat` and `prod` Environments.
3. Create the variable groups listed in [`docs/setup-guide.md`](docs/setup-guide.md).
4. Create a pipeline from `.azuredevops/azure-pipelines.yml` and run it for `dev`.

### Verify
1. The pipeline's smoke stage passes.
2. Eventstream shows the source and both destinations as active.
3. Query the KQL database and Lakehouse table; counts reconcile with the producer run summary (`tests/e2e/reconcile.py`).

### Clean up
```bash
bash scripts/teardown.sh --resource-group <dev-resource-group> --workspace-name <dev-workspace> --yes
```
Run without `--yes` first to see what would be removed (`--dry-run`). See [`docs/runbooks/teardown.md`](docs/runbooks/teardown.md).

Full walkthrough and troubleshooting: [`docs/setup-guide.md`](docs/setup-guide.md)

---

## 5. Repository Structure
```text
├── .azuredevops/   # Multi-stage CI/CD YAML pipelines
├── .blueprint/     # Specification, backlog, build progress
├── .github/        # Copilot instructions, agents, prompts, skills
├── contracts/      # Versioned event schema
├── docs/           # ADRs, setup guide, security, FinOps, runbooks
├── fabric/         # Eventstream, KQL, notebooks
├── infra/          # Modular Bicep and environment parameters
├── scripts/        # Fabric deployment, roles, verify, teardown
├── src/            # .NET 10 transaction producer
└── tests/          # Unit and end-to-end reconciliation tests
```

---

## 6. Validation Status

| Check | Status |
| :--- | :--- |
| Bicep build and lint (local, `az bicep` 0.46.1) | Passed |
| Producer unit tests (`dotnet test`, 10 tests) | Passed |
| Contract validation (`scripts/validate_contracts.py`) | Passed |
| Fabric dry run (`deploy_fabric.py --dry-run`) | Passed (no live Fabric calls) |
| Dev deployment (`azd up` or pipeline) | Not yet run |
| Pipeline run | Not yet run |
| Load test (throughput, p95 latency) | Not yet run. Targets are not measured. |

Sample data is synthetic. This blueprint is not a compliance certification.

---

## Need Help Implementing This in Production?
Built and maintained by **Narendra Rawat** — Senior .NET, Azure & Agentic AI Architect (15+ years experience).

* **Architecture Audits & Custom Implementations:** [LinkedIn Profile URL] | [Portfolio / Booking Link]
* **Video Walkthroughs:** [YouTube Channel Link]
