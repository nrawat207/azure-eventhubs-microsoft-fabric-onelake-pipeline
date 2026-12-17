#!/usr/bin/env bash
# azd postprovision hook. Runs the same Fabric deploy and role assignment as the pipeline.
set -euo pipefail

: "${FABRIC_CAPACITY_ID:?Set it with: azd env set FABRIC_CAPACITY_ID <capacity-guid>}"
: "${AZURE_RESOURCE_GROUP:?azd did not set AZURE_RESOURCE_GROUP}"

outputs="$(mktemp)"
trap 'rm -f "$outputs"' EXIT

args=(--capacity-id "$FABRIC_CAPACITY_ID" --outputs "$outputs")
if [ -n "${EVENTHUB_CONNECTION_ID:-}" ]; then
  args+=(--eventhub-connection-id "$EVENTHUB_CONNECTION_ID")
fi
python scripts/fabric/deploy_fabric.py "${args[@]}"

principal="$(python -c 'import json,sys; print(json.load(open(sys.argv[1])).get("workspaceIdentityObjectId", ""))' "$outputs")"
if [ -z "$principal" ]; then
  echo "workspaceIdentityObjectId missing from Fabric outputs" >&2
  exit 1
fi

namespace="$(az eventhubs namespace list --resource-group "$AZURE_RESOURCE_GROUP" --query "[0].name" -o tsv)"
scripts/assign_roles.sh --resource-group "$AZURE_RESOURCE_GROUP" --namespace "$namespace" --principal-id "$principal"
