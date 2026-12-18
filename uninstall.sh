#!/usr/bin/env bash
set -euo pipefail

SHARE_DIR="$HOME/.local/share/oc-daily"
BIN_LINK="$HOME/.local/bin/oc-daily"

REMOVED=0

if [[ -L "$BIN_LINK" ]] || [[ -f "$BIN_LINK" ]]; then
  rm -f "$BIN_LINK"
  echo "Removed: $BIN_LINK"
  REMOVED=1
fi

if [[ -d "$SHARE_DIR" ]]; then
  # List contents before removing
  for item in "$SHARE_DIR"/*; do
    if [[ -e "$item" ]]; then
      echo "Removed: $item"
    fi
  done
  rm -rf "$SHARE_DIR"
  REMOVED=1
fi

if [[ "$REMOVED" -eq 1 ]]; then
  echo "✓ Uninstalled oc-daily."
else
  echo "oc-daily not found, nothing to uninstall."
fi