#!/usr/bin/env bash
# Runs every local check in the repository. Fails on the first real error.
# Tools that are not installed are reported as SKIP, never as PASS.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PYTHON_BIN="${PYTHON:-}"
if [[ -z "$PYTHON_BIN" ]]; then
  if [[ -x "$ROOT/.venv/bin/python" ]]; then
    PYTHON_BIN="$ROOT/.venv/bin/python"
  elif [[ -x "$ROOT/.venv/Scripts/python.exe" ]]; then
    PYTHON_BIN="$ROOT/.venv/Scripts/python.exe"
  elif command -v python3 >/dev/null 2>&1; then
    PYTHON_BIN="python3"
  elif command -v python >/dev/null 2>&1; then
    PYTHON_BIN="python"
  fi
fi

have() { command -v "$1" >/dev/null 2>&1; }

step() { printf '\n==> %s\n' "$1"; }
skip() { printf 'SKIP: %s\n' "$1"; }

step "Shell syntax (bash -n)"
while IFS= read -r -d '' f; do
  bash -n "$f"
  echo "ok  $f"
done < <(find scripts -type f -name '*.sh' -print0)

step "Python syntax (py_compile)"
if [[ -n "$PYTHON_BIN" ]]; then
  while IFS= read -r -d '' f; do
    "$PYTHON_BIN" -m py_compile "$f"
    echo "ok  $f"
  done < <(find scripts tests fabric -type f -name '*.py' -print0 2>/dev/null)
else
  skip "no Python interpreter found"
fi

step "Contract validation"
if [[ -n "$PYTHON_BIN" ]] && "$PYTHON_BIN" -c "import jsonschema" >/dev/null 2>&1; then
  "$PYTHON_BIN" scripts/validate_contracts.py
else
  skip "python with jsonschema not available (create .venv and pip install jsonschema)"
fi

step "Bicep build and lint"
if have az && az bicep version >/dev/null 2>&1 && [[ -f infra/main.bicep ]]; then
  az bicep build --file infra/main.bicep --stdout >/dev/null
  echo "ok  infra/main.bicep build"
  az bicep lint --file infra/main.bicep
  echo "ok  infra/main.bicep lint"
else
  skip "az bicep or infra/main.bicep not available"
fi

step ".NET build and test"
DOTNET=""
for candidate in dotnet dotnet.exe; do
  if have "$candidate"; then DOTNET="$candidate"; break; fi
done
if [[ -n "$DOTNET" && -f src/Producer/Producer.csproj ]]; then
  # A Windows dotnet.exe (reached from WSL) needs native project paths.
  native() {
    if [[ "$DOTNET" == *.exe ]] && have wslpath; then wslpath -w "$1"; else printf '%s' "$1"; fi
  }
  "$DOTNET" build "$(native src/Producer/Producer.csproj)" -warnaserror --nologo
  if [[ -d tests/Producer.Tests ]]; then
    "$DOTNET" test "$(native tests/Producer.Tests/Producer.Tests.csproj)" --nologo
  fi
else
  skip "dotnet or src/Producer/Producer.csproj not available"
fi

step "Verify finished"
echo "All executed checks passed. Skipped checks are listed above and are NOT RUN."
