#!/usr/bin/env bash
# Validate the marketplace and its plugins.
# Usage: scripts/validate.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if ! command -v claude >/dev/null 2>&1; then
  echo "Error: 'claude' CLI not found on PATH." >&2
  exit 127
fi

echo "Validating marketplace at $REPO_ROOT ..."
claude plugin validate "$REPO_ROOT"
