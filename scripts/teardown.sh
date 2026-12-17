#!/usr/bin/env bash
# Tears down the Fabric workspace and the Azure resource group.
# Destructive: requires --yes. Use --dry-run to see the plan without changes.
set -euo pipefail

RESOURCE_GROUP=""
WORKSPACE_NAME="${FABRIC_WORKSPACE_NAME:-bfsi-pipeline}"
CONFIRM=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: scripts/teardown.sh --resource-group <rg> --yes [--workspace-name <name>] [--dry-run]

  --yes              Required. Confirms deletion of the Fabric workspace and resource group.
  --workspace-name   Fabric workspace display name (default: bfsi-pipeline).
  --dry-run          Print the plan; make no changes.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --resource-group) RESOURCE_GROUP="$2"; shift 2 ;;
    --workspace-name) WORKSPACE_NAME="$2"; shift 2 ;;
    --yes) CONFIRM=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ -z "$RESOURCE_GROUP" ]]; then
  echo "--resource-group is required" >&2
  usage >&2
  exit 2
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PYTHON=""
for candidate in "$REPO_ROOT/.venv/bin/python" "$REPO_ROOT/.venv/Scripts/python.exe" python3 python; do
  if command -v "$candidate" >/dev/null 2>&1 || [[ -x "$candidate" ]]; then
    PYTHON="$candidate"
    break
  fi
done
if [[ -z "$PYTHON" ]]; then
  echo "Python 3 is required" >&2
  exit 1
fi

# A Windows interpreter (python.exe, also reached from WSL) needs a native script path.
SCRIPT="$REPO_ROOT/scripts/fabric/deploy_fabric.py"
if [[ "$PYTHON" == *.exe ]]; then
  if command -v wslpath >/dev/null 2>&1; then
    SCRIPT="$(wslpath -w "$SCRIPT")"
  elif command -v cygpath >/dev/null 2>&1; then
    SCRIPT="$(cygpath -w "$SCRIPT")"
  fi
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  "$PYTHON" "$SCRIPT" --teardown --yes --workspace-name "$WORKSPACE_NAME" --dry-run
  echo "DRY RUN: would run az group delete --name $RESOURCE_GROUP --yes --no-wait"
  exit 0
fi

if [[ "$CONFIRM" -ne 1 ]]; then
  echo "Refusing to delete without --yes" >&2
  exit 2
fi

"$PYTHON" "$SCRIPT" --teardown --yes --workspace-name "$WORKSPACE_NAME"
az group delete --name "$RESOURCE_GROUP" --yes --no-wait
echo "Resource group '$RESOURCE_GROUP' deletion started (no-wait)."
