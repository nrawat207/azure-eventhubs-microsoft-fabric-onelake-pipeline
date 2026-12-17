---
applyTo: "fabric/**,scripts/**"
---
- Idempotent: look up by display name, then create or update.
- Handle long-running operations (202 with polling), 429 Retry-After and pagination.
- Tokens come from `DefaultAzureCredential`; never print them. Support `--dry-run`.
- Shell scripts use `set -euo pipefail`. Teardown requires an explicit `--yes`.
