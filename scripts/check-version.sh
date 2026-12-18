#!/usr/bin/env bash
# scripts/check-version.sh — Verify VERSION in bin/oc-daily matches git tag
# Usage: check-version.sh [TAG]
# If TAG is provided (e.g., from CI), it must match the VERSION in bin/oc-daily.
# If TAG is not provided, just prints the version.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BIN_OC_DAILY="$ROOT_DIR/bin/oc-daily"

if [[ ! -f "$BIN_OC_DAILY" ]]; then
  echo "Error: $BIN_OC_DAILY not found" >&2
  exit 1
fi

# Extract VERSION from bin/oc-daily
VERSION_LINE=$(grep -E '^VERSION=' "$BIN_OC_DAILY" | head -1)
if [[ -z "$VERSION_LINE" ]]; then
  echo "Error: VERSION not found in $BIN_OC_DAILY" >&2
  exit 1
fi

VERSION="${VERSION_LINE#VERSION=}"
VERSION="${VERSION%\"}"
VERSION="${VERSION#\"}"

if [[ -z "$VERSION" ]]; then
  echo "Error: VERSION is empty" >&2
  exit 1
fi

EXPECTED="oc-daily v$VERSION"

if [[ $# -eq 1 ]]; then
  TAG="$1"
  # Normalize tag: remove leading 'v' if present for comparison
  TAG_VERSION="${TAG#v}"
  if [[ "$TAG_VERSION" != "$VERSION" ]]; then
    echo "Error: Version mismatch" >&2
    echo "  bin/oc-daily VERSION: $VERSION" >&2
    echo "  Git tag:              $TAG" >&2
    exit 1
  fi
  echo "OK: Version $VERSION matches tag $TAG"
else
  echo "$EXPECTED"
fi