"""Validate contract samples against the JSON Schema.

Valid samples must pass. Invalid samples must fail, so the validator
also proves the schema rejects bad events.
"""

import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator, FormatChecker

ROOT = Path(__file__).resolve().parent.parent
CONTRACTS = ROOT / "contracts"
SCHEMA_PATH = CONTRACTS / "transaction.v1.schema.json"
VALID_SAMPLES = CONTRACTS / "samples" / "transactions.valid.json"
INVALID_SAMPLES = CONTRACTS / "samples" / "transactions.invalid.json"


def load(path: Path):
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def main() -> int:
    validator = Draft202012Validator(load(SCHEMA_PATH), format_checker=FormatChecker())
    failures = []

    valid_events = load(VALID_SAMPLES)
    for index, event in enumerate(valid_events):
        for error in sorted(validator.iter_errors(event), key=lambda e: list(e.path)):
            location = "/".join(map(str, error.path)) or "<root>"
            failures.append(f"valid[{index}]: {location}: {error.message}")

    invalid_events = load(INVALID_SAMPLES)
    for index, event in enumerate(invalid_events):
        if validator.is_valid(event):
            failures.append(f"invalid[{index}]: schema accepted an event that must be rejected")

    if failures:
        print("Contract validation FAILED:")
        for failure in failures:
            print(f"  - {failure}")
        return 1

    print(
        f"Contract validation passed: {len(valid_events)} valid sample(s), "
        f"{len(invalid_events)} invalid sample(s) rejected."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
