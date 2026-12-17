"""End-to-end reconciliation: stored rows vs distinct transactions, duplicates and ingest latency.

Queries the Eventhouse raw_transactions table for the last N minutes of ingestion. Delivery is
at-least-once, so duplicates are expected and are counted, not treated as errors.

Latency is the time from eventTimeUtc (set by the producer) to the ingestion time seen by Kusto.
It approximates event-to-queryable. Clock skew between the producer and Fabric is included.

Pass --sent with the eventsSent value from the producer run summary to compare sent against stored.
Without --sent, only stored figures are reported.

Usage:
  python tests/e2e/reconcile.py --kql-uri https://<eventhouse>.kusto.fabric.microsoft.com \
      --database <kql-db> --minutes 10 [--sent <producer eventsSent>]

Exit codes: 0 pass, 1 check failed (missing events or p95 above target), 2 query or setup error.
"""

from __future__ import annotations

import argparse
import json
import sys
import urllib.error
import urllib.request
from typing import Any

KUSTO_SCOPE = "https://kusto.kusto.windows.net/.default"
P95_TARGET_SECONDS = 30.0
TABLE = "raw_transactions"

_CREDENTIAL: Any = None


class ReconcileError(RuntimeError):
    """The query could not run or returned no result table."""


def _access_token(scope: str) -> str:
    global _CREDENTIAL
    if _CREDENTIAL is None:
        from azure.identity import DefaultAzureCredential  # noqa: PLC0415

        _CREDENTIAL = DefaultAzureCredential()
    return _CREDENTIAL.get_token(scope).token


def build_query(minutes: int) -> str:
    if minutes < 1:
        raise ValueError("--minutes must be at least 1")
    return (
        f"{TABLE}\n"
        f"| where ingestion_time() > ago({minutes}m)\n"
        "| extend ingestedAt = ingestion_time()\n"
        "| extend latencySeconds = datetime_diff('millisecond', ingestedAt, eventTimeUtc) / 1000.0\n"
        "| summarize storedRows = count(), distinctTransactions = dcount(transactionId), "
        "p95LatencySeconds = percentile(latencySeconds, 95)\n"
    )


def run_query(kql_uri: str, database: str, csl: str) -> dict[str, Any]:
    base = kql_uri.rstrip("/")
    body = json.dumps({"db": database, "csl": csl}).encode("utf-8")
    request = urllib.request.Request(f"{base}/v1/rest/query", data=body, method="POST")
    request.add_header("Content-Type", "application/json")
    request.add_header("Accept", "application/json")
    request.add_header("Authorization", f"Bearer {_access_token(KUSTO_SCOPE)}")
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:500]
        raise ReconcileError(f"Kusto query failed: HTTP {exc.code}: {detail}") from exc


def primary_row(payload: dict[str, Any]) -> dict[str, Any]:
    tables = payload.get("Tables") or []
    primary = next((t for t in tables if t.get("TableName") == "PrimaryResult"), None)
    if primary is None or not primary.get("Rows"):
        raise ReconcileError("Kusto response has no PrimaryResult row")
    columns = [c["ColumnName"] for c in primary["Columns"]]
    return dict(zip(columns, primary["Rows"][0]))


def evaluate(row: dict[str, Any], sent: int | None) -> tuple[list[str], bool]:
    stored = int(row["storedRows"] or 0)
    distinct = int(row["distinctTransactions"] or 0)
    p95 = row["p95LatencySeconds"]
    lines = [
        f"stored rows:            {stored}",
        f"distinct transactionId: {distinct}",
        f"duplicate rows:         {stored - distinct} (at-least-once delivery; deduplicate in KQL)",
    ]
    ok = True
    if p95 is None:
        lines.append("p95 ingest latency:    NO DATA")
        ok = False
    else:
        p95 = float(p95)
        verdict = "PASS" if p95 <= P95_TARGET_SECONDS else "FAIL"
        ok = ok and verdict == "PASS"
        lines.append(f"p95 ingest latency:    {p95:.1f} s (target <= {P95_TARGET_SECONDS:.0f} s) {verdict}")
    if sent is None:
        lines.append("sent vs stored:         NOT PROVIDED (pass --sent from the producer run summary)")
    else:
        missing = sent - distinct
        verdict = "PASS" if missing <= 0 else "FAIL"
        ok = ok and verdict == "PASS"
        lines.append(f"sent: {sent}, distinct stored: {distinct}, missing: {max(missing, 0)} {verdict}")
    return lines, ok


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--kql-uri", required=True, help="Eventhouse query service URI (queryServiceUri)")
    parser.add_argument("--database", required=True, help="KQL database name")
    parser.add_argument("--minutes", type=int, default=10, help="Ingestion window in minutes (default 10)")
    parser.add_argument("--sent", type=int, help="eventsSent from the producer run summary")
    args = parser.parse_args(argv)

    try:
        payload = run_query(args.kql_uri, args.database, build_query(args.minutes))
        lines, ok = evaluate(primary_row(payload), args.sent)
    except (ReconcileError, ValueError, KeyError, TypeError, urllib.error.URLError) as exc:
        print(f"reconcile error: {exc}", file=sys.stderr)
        return 2

    print(f"window: last {args.minutes} min of ingestion into database {args.database}")
    for line in lines:
        print(line)
    print("RESULT: PASS" if ok else "RESULT: FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
