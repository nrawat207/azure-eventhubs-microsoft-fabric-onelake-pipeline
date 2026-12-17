#!/usr/bin/env bash
# Grants the Fabric workspace identity the "Azure Event Hubs Data Receiver" role
# on the Event Hubs namespace. Idempotent: an existing assignment is left as is.
set -euo pipefail

RESOURCE_GROUP=""
NAMESPACE=""
PRINCIPAL_ID=""
DRY_RUN=0
ROLE_NAME="Azure Event Hubs Data Receiver"

usage() {
  cat <<'EOF'
Usage: scripts/assign_roles.sh --resource-group <rg> --namespace <eventhub-ns> --principal-id <object-id> [--dry-run]

  --principal-id   Object id of the Fabric workspace identity (from deploy_fabric.py --outputs).
  --dry-run        Print the command that would run; make no changes.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --resource-group) RESOURCE_GROUP="$2"; shift 2 ;;
    --namespace) NAMESPACE="$2"; shift 2 ;;
    --principal-id) PRINCIPAL_ID="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ -z "$RESOURCE_GROUP" || -z "$NAMESPACE" || -z "$PRINCIPAL_ID" ]]; then
  echo "--resource-group, --namespace and --principal-id are required" >&2
  usage >&2
  exit 2
fi

SCOPE=$(az eventhubs namespace show --resource-group "$RESOURCE_GROUP" --name "$NAMESPACE" --query id -o tsv 2>/dev/null || true)
if [[ -z "$SCOPE" && "$DRY_RUN" -eq 0 ]]; then
  echo "Event Hubs namespace '$NAMESPACE' not found in '$RESOURCE_GROUP'" >&2
  exit 1
fi
SCOPE="${SCOPE:-/subscriptions/<subscription-id>/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.EventHub/namespaces/$NAMESPACE}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "DRY RUN: would assign '$ROLE_NAME' to principal $PRINCIPAL_ID on scope $SCOPE"
  exit 0
fi

EXISTING=$(az role assignment list --assignee "$PRINCIPAL_ID" --scope "$SCOPE" \
  --query "[?roleDefinitionName=='$ROLE_NAME'] | length(@)" -o tsv)
if [[ "$EXISTING" -gt 0 ]]; then
  echo "exists   '$ROLE_NAME' already assigned to $PRINCIPAL_ID"
  exit 0
fi

az role assignment create --assignee-object-id "$PRINCIPAL_ID" --assignee-principal-type ServicePrincipal \
  --role "$ROLE_NAME" --scope "$SCOPE" -o none
echo "created  '$ROLE_NAME' for $PRINCIPAL_ID"
echo "Role propagation can take a few minutes. Re-run deploy_fabric.py after it completes."
