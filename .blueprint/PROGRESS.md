# Progress
| ID | Status (TODO/DONE/BLOCKED) | Files | Check and result |
|---|---|---|---|
| T01 | DONE | LICENSE, .gitignore, contracts/transaction.v1.schema.json, contracts/samples/*.json, scripts/validate_contracts.py | `.venv\Scripts\python.exe scripts\validate_contracts.py` → passed (3 valid accepted, 1 invalid rejected) |
| T02 | DONE | scripts/verify.sh, .gitattributes (LF for *.sh/*.py/*.bicep/*.json/*.yml/*.kql) | `bash scripts/verify.sh` → exit 0; syntax + contract checks ran; Bicep and .NET SKIP (not yet present). Note: CRLF in scripts broke WSL bash, fixed via .gitattributes |
| T03-T14 | TODO | | |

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
## Needs owner input
