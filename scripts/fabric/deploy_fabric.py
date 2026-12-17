#!/usr/bin/env python3
"""Idempotently create or update the Fabric items for the BFSI pipeline.

Order: workspace, capacity, workspace identity, Eventhouse, KQL database,
KQL scripts (fabric/kql), Lakehouse, Eventstream.

The Eventstream needs an Event Hubs connection id, which is created in the
Fabric portal (see docs/runbooks/create-eventhub-connection.md). Without
--eventhub-connection-id the Eventstream step is skipped. A normal sequence is:
run once to create the identity, grant it access with scripts/assign_roles.sh,
then run again with the connection id.

Usage:
  python scripts/fabric/deploy_fabric.py --dry-run
  python scripts/fabric/deploy_fabric.py --capacity-id <guid> [--eventhub-connection-id <guid>]
  python scripts/fabric/deploy_fabric.py --teardown --yes --workspace-name <name>
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
FABRIC_API = "https://api.fabric.microsoft.com/v1"
FABRIC_SCOPE = "https://api.fabric.microsoft.com/.default"
KUSTO_SCOPE = "https://kusto.kusto.windows.net/.default"
EVENTSTREAM_TEMPLATE = REPO_ROOT / "fabric" / "eventstream" / "eventstream.template.json"
KQL_DIR = REPO_ROOT / "fabric" / "kql"
MAX_RETRIES = 5
DEFAULT_RETRY_AFTER_S = 5
OPERATION_TIMEOUT_S = 900
PLACEHOLDER_RE = re.compile(r"\{\{([A-Z0-9_]+)\}\}")
DRY_RUN_ID = "00000000-0000-0000-0000-000000000000"

_CREDENTIAL: Any = None


class FabricError(RuntimeError):
    """A Fabric or Kusto REST call failed, or a long-running operation did not finish."""


def _access_token(scope: str) -> str:
    # Imported lazily so --dry-run and --help work without the Azure SDK or a sign-in.
    global _CREDENTIAL
    if _CREDENTIAL is None:
        from azure.identity import DefaultAzureCredential  # noqa: PLC0415

        _CREDENTIAL = DefaultAzureCredential()
    return _CREDENTIAL.get_token(scope).token


def _retry_after(headers: Any) -> float:
    try:
        return float(headers.get("Retry-After", DEFAULT_RETRY_AFTER_S))
    except (TypeError, ValueError):
        return DEFAULT_RETRY_AFTER_S


class FabricClient:
    """Minimal REST client: bearer auth, 429 retry, long-running operation polling, paging."""

    def _send(self, method: str, url: str, body: Any, scope: str) -> tuple[int, Any, Any]:
        data = json.dumps(body).encode("utf-8") if body is not None else None
        for attempt in range(MAX_RETRIES + 1):
            request = urllib.request.Request(url, data=data, method=method)
            request.add_header("Authorization", f"Bearer {_access_token(scope)}")
            if data is not None:
                request.add_header("Content-Type", "application/json")
            try:
                with urllib.request.urlopen(request, timeout=60) as response:
                    status, headers, raw = response.status, response.headers, response.read()
            except urllib.error.HTTPError as err:
                status, headers, raw = err.code, err.headers, err.read()
            if status == 429 and attempt < MAX_RETRIES:
                time.sleep(_retry_after(headers))
                continue
            return status, headers, _decode(raw)
        raise FabricError(f"{method} {url}: still throttled after {MAX_RETRIES} retries")

    def call(self, method: str, path_or_url: str, body: Any = None, scope: str = FABRIC_SCOPE) -> Any:
        url = path_or_url if path_or_url.startswith("https://") else FABRIC_API + path_or_url
        status, headers, payload = self._send(method, url, body, scope)
        if status == 202:
            location = headers.get("Location")
            if not location:
                raise FabricError(f"{method} {url}: HTTP 202 without a Location header")
            return self._wait(location, _retry_after(headers), scope)
        if status >= 400:
            raise FabricError(f"{method} {url} failed with HTTP {status}: {payload}")
        return payload

    def _wait(self, location: str, delay: float, scope: str) -> Any:
        deadline = time.monotonic() + OPERATION_TIMEOUT_S
        while time.monotonic() < deadline:
            time.sleep(delay)
            status, headers, payload = self._send("GET", location, None, scope)
            if status >= 400:
                raise FabricError(f"operation poll {location} failed with HTTP {status}: {payload}")
            state = payload.get("status") if isinstance(payload, dict) else None
            if state == "Failed":
                raise FabricError(f"operation {location} failed: {payload}")
            if status == 202 or state in ("Running", "NotStarted"):
                delay = _retry_after(headers)
                continue
            if state == "Succeeded":
                _, _, result = self._send("GET", f"{location}/result", None, scope)
                return result
            return payload
        raise FabricError(f"operation {location} did not finish within {OPERATION_TIMEOUT_S}s")

    def list_all(self, path: str) -> list[dict[str, Any]]:
        items: list[dict[str, Any]] = []
        url: str | None = path
        while url:
            page = self.call("GET", url)
            items.extend(page.get("value", []))
            url = page.get("continuationUri")
        return items

    def find_workspace(self, name: str) -> dict[str, Any] | None:
        return next((w for w in self.list_all("/workspaces") if w.get("displayName") == name), None)

    def find_item(self, workspace_id: str, item_type: str, name: str) -> dict[str, Any] | None:
        listing = self.list_all(f"/workspaces/{workspace_id}/items?type={item_type}")
        return next((i for i in listing if i.get("displayName") == name), None)


def _decode(raw: bytes) -> Any:
    if not raw:
        return None
    try:
        return json.loads(raw)
    except ValueError:
        return raw.decode("utf-8", errors="replace")


def ensure_item(
    client: FabricClient,
    workspace_id: str,
    item_type: str,
    name: str,
    create_path: str,
    extra_body: dict[str, Any] | None = None,
) -> dict[str, Any]:
    existing = client.find_item(workspace_id, item_type, name)
    if existing:
        print(f"exists   {item_type} '{name}'")
        return existing
    body = {"displayName": name, **(extra_body or {})}
    created = client.call("POST", f"/workspaces/{workspace_id}/{create_path}", body)
    print(f"created  {item_type} '{name}'")
    return created


def kql_statements(text: str) -> list[str]:
    """Split a KQL file into management commands. Each command starts with '.' at column 0."""
    statements: list[str] = []
    current: list[str] = []
    for line in text.splitlines():
        if line.startswith("//"):
            continue
        if line.startswith(".") and current:
            statements.append("\n".join(current).strip())
            current = []
        current.append(line)
    if current:
        statements.append("\n".join(current).strip())
    return [s for s in statements if s]


def render_eventstream(values: dict[str, str]) -> str:
    text = EVENTSTREAM_TEMPLATE.read_text(encoding="utf-8")
    missing = sorted(set(PLACEHOLDER_RE.findall(text)) - values.keys())
    if missing:
        raise FabricError(f"eventstream template placeholders without values: {missing}")
    rendered = PLACEHOLDER_RE.sub(lambda m: values[m.group(1)], text)
    json.loads(rendered)  # fail fast if the template is not valid JSON
    return rendered


def kql_files() -> list[Path]:
    return sorted(KQL_DIR.glob("*.kql"))


def count_kql_statements() -> int:
    return sum(len(kql_statements(p.read_text(encoding="utf-8"))) for p in kql_files())


def dry_run(args: argparse.Namespace) -> None:
    print("DRY RUN: no Fabric or Kusto calls are made and no credentials are read.")
    if args.teardown:
        print(f"would delete workspace '{args.workspace_name}' (requires --yes)")
        return
    connection = args.eventhub_connection_id or DRY_RUN_ID
    rendered = render_eventstream(
        {
            "EVENTHUB_CONNECTION_ID": connection,
            "CONSUMER_GROUP": args.consumer_group,
            "WORKSPACE_ID": DRY_RUN_ID,
            "KQL_DATABASE_ITEM_ID": DRY_RUN_ID,
            "KQL_DATABASE_NAME": args.kql_database_name,
            "LAKEHOUSE_ITEM_ID": DRY_RUN_ID,
        }
    )
    steps = [
        f"workspace '{args.workspace_name}': find or create; assign capacity '{args.capacity_id or '<capacity-id>'}' if different",
        "workspace identity: provision (long-running operation)",
        f"Eventhouse '{args.eventhouse_name}': find or create",
        f"KQL database '{args.kql_database_name}': find or create (ReadWrite, parent Eventhouse)",
        f"KQL: apply {count_kql_statements()} management commands from {KQL_DIR.relative_to(REPO_ROOT)}",
        f"Lakehouse '{args.lakehouse_name}': find or create",
    ]
    if args.eventhub_connection_id:
        steps.append(
            f"Eventstream '{args.eventstream_name}': create, or update the definition if it exists "
            f"({len(rendered)} bytes rendered from {EVENTSTREAM_TEMPLATE.relative_to(REPO_ROOT)})"
        )
    else:
        steps.append("Eventstream: SKIPPED (no --eventhub-connection-id; see the runbook)")
    for number, step in enumerate(steps, start=1):
        print(f"{number}. {step}")


def deploy(args: argparse.Namespace) -> None:
    client = FabricClient()
    workspace = client.find_workspace(args.workspace_name)
    if workspace is None:
        workspace = client.call("POST", "/workspaces", {"displayName": args.workspace_name})
        print(f"created  workspace '{args.workspace_name}'")
    else:
        print(f"exists   workspace '{args.workspace_name}'")
    workspace_id = workspace["id"]

    if workspace.get("capacityId") != args.capacity_id:
        client.call("POST", f"/workspaces/{workspace_id}/assignToCapacity", {"capacityId": args.capacity_id})
        print("assigned workspace to capacity")

    identity = client.call("POST", f"/workspaces/{workspace_id}/provisionIdentity")
    print("workspace identity provisioned")

    eventhouse = ensure_item(client, workspace_id, "Eventhouse", args.eventhouse_name, "eventhouses")
    kql_database = ensure_item(
        client,
        workspace_id,
        "KQLDatabase",
        args.kql_database_name,
        "kqlDatabases",
        {"creationPayload": {"databaseType": "ReadWrite", "parentEventhouseItemId": eventhouse["id"]}},
    )
    kql_details = client.call("GET", f"/workspaces/{workspace_id}/kqlDatabases/{kql_database['id']}")
    query_uri = kql_details["properties"]["queryServiceUri"]
    for path in kql_files():
        for statement in kql_statements(path.read_text(encoding="utf-8")):
            client.call("POST", f"{query_uri}/v1/rest/mgmt", {"db": args.kql_database_name, "csl": statement}, KUSTO_SCOPE)
        print(f"applied  {path.relative_to(REPO_ROOT)}")

    lakehouse = ensure_item(client, workspace_id, "Lakehouse", args.lakehouse_name, "items", {"type": "Lakehouse"})

    if args.eventhub_connection_id:
        rendered = render_eventstream(
            {
                "EVENTHUB_CONNECTION_ID": args.eventhub_connection_id,
                "CONSUMER_GROUP": args.consumer_group,
                "WORKSPACE_ID": workspace_id,
                "KQL_DATABASE_ITEM_ID": kql_database["id"],
                "KQL_DATABASE_NAME": args.kql_database_name,
                "LAKEHOUSE_ITEM_ID": lakehouse["id"],
            }
        )
        parts = [{"path": "eventstream.json", "payload": base64.b64encode(rendered.encode()).decode(), "payloadType": "InlineBase64"}]
        existing = client.find_item(workspace_id, "Eventstream", args.eventstream_name)
        if existing:
            client.call("POST", f"/workspaces/{workspace_id}/items/{existing['id']}/updateDefinition", {"definition": {"parts": parts}})
            print(f"updated  Eventstream '{args.eventstream_name}' definition")
        else:
            client.call("POST", f"/workspaces/{workspace_id}/eventstreams", {"displayName": args.eventstream_name, "definition": {"parts": parts}})
            print(f"created  Eventstream '{args.eventstream_name}'")
    else:
        print("skipped  Eventstream: pass --eventhub-connection-id (see docs/runbooks/create-eventhub-connection.md)")

    if args.outputs:
        outputs = {
            "workspaceId": workspace_id,
            "workspaceIdentityObjectId": identity.get("servicePrincipalId") if isinstance(identity, dict) else None,
            "eventhouseId": eventhouse["id"],
            "kqlDatabaseItemId": kql_database["id"],
            "kqlDatabaseName": args.kql_database_name,
            "queryServiceUri": query_uri,
            "lakehouseItemId": lakehouse["id"],
        }
        Path(args.outputs).write_text(json.dumps(outputs, indent=2), encoding="utf-8")
        print(f"wrote    {args.outputs} (ids only, no secrets)")


def teardown(args: argparse.Namespace) -> None:
    client = FabricClient()
    workspace = client.find_workspace(args.workspace_name)
    if workspace is None:
        print(f"not found workspace '{args.workspace_name}'; nothing to delete")
        return
    client.call("DELETE", f"/workspaces/{workspace['id']}")
    print(f"deleted  workspace '{args.workspace_name}' and its items")


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--workspace-name", default=os.environ.get("FABRIC_WORKSPACE_NAME", "bfsi-pipeline"))
    parser.add_argument("--capacity-id", default=os.environ.get("FABRIC_CAPACITY_ID"), help="Fabric capacity GUID")
    parser.add_argument("--eventhouse-name", default="bfsi_eventhouse")
    parser.add_argument("--kql-database-name", default="bfsi_transactions")
    parser.add_argument("--lakehouse-name", default="bfsi_lakehouse")
    parser.add_argument("--eventstream-name", default="bfsi_transactions_es")
    parser.add_argument(
        "--eventhub-connection-id",
        default=os.environ.get("EVENTHUB_CONNECTION_ID"),
        help="Fabric connection id for the Event Hubs source (created in the portal)",
    )
    parser.add_argument(
        "--consumer-group",
        default="fabric-eventstream",
        help="Dedicated consumer group for Fabric; must not be $Default",
    )
    parser.add_argument("--outputs", help="Write item ids (no secrets) to this JSON file")
    parser.add_argument("--dry-run", action="store_true", help="Print the plan without calling Fabric")
    parser.add_argument("--teardown", action="store_true", help="Delete the Fabric workspace")
    parser.add_argument("--yes", action="store_true", help="Confirm a destructive action (teardown)")
    args = parser.parse_args(argv)
    if args.teardown and not args.yes:
        parser.error("--teardown deletes the workspace and requires --yes")
    if not args.dry_run and not args.teardown and not args.capacity_id:
        parser.error("--capacity-id (or FABRIC_CAPACITY_ID) is required")
    if args.dry_run and not args.capacity_id:
        args.capacity_id = DRY_RUN_ID
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        if args.dry_run:
            dry_run(args)
        elif args.teardown:
            teardown(args)
        else:
            deploy(args)
    except FabricError as err:
        print(f"ERROR: {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
