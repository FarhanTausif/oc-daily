#!/usr/bin/env bash
set -euo pipefail

REPO="${OC_DAILY_REPO:-FarhanTausif/oc-daily}"
# OC_DAILY_REF supports branch or tag (e.g., "main" or "v0.2.0")
# OC_DAILY_BRANCH is kept for backward compatibility
REF="${OC_DAILY_REF:-${OC_DAILY_BRANCH:-main}}"
SHARE_DIR="$HOME/.local/share/oc-daily"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$SHARE_DIR" "$BIN_DIR"

# Detect if running from a local clone (not piped from curl)
# Local mode only when BASH_SOURCE[0] is a real file next to bin/ and lib/
SCRIPT_DIR="$(pwd)"
IS_LOCAL=0
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -d "$SCRIPT_DIR/bin" && -d "$SCRIPT_DIR/lib" ]]; then
    IS_LOCAL=1
  fi
fi

if [[ "$IS_LOCAL" -eq 1 ]]; then
  echo "Installing oc-daily from local directory..."
  # Copy all runtime directories (bin, lib, and any others like share)
  for d in "$SCRIPT_DIR"/*/; do
    dirname="$(basename "$d")"
    # Skip non-runtime directories
    case "$dirname" in
      bin|lib|share) ;;
      *) continue ;;
    esac
    rm -rf "${SHARE_DIR:?}/$dirname"
    cp -R "$d" "$SHARE_DIR/"
  done
else
  echo "Downloading oc-daily from https://github.com/${REPO} (${REF})..."
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  # Support both branch and tag refs
  if [[ "$REF" == v* ]]; then
    curl -fsSL "https://github.com/${REPO}/archive/refs/tags/${REF}.tar.gz" -o "$TMP_DIR/oc-daily.tar.gz"
  else
    curl -fsSL "https://github.com/${REPO}/archive/refs/heads/${REF}.tar.gz" -o "$TMP_DIR/oc-daily.tar.gz"
  fi
  tar -xzf "$TMP_DIR/oc-daily.tar.gz" -C "$TMP_DIR"
  EXTRACTED_DIR="$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  for d in "$EXTRACTED_DIR"/*/; do
    dirname="$(basename "$d")"
    case "$dirname" in
      bin|lib|share) ;;
      *) continue ;;
    esac
    rm -rf "${SHARE_DIR:?}/$dirname"
    cp -R "$d" "$SHARE_DIR/"
  done
fi

chmod +x "$SHARE_DIR/bin/oc-daily"
ln -sf "$SHARE_DIR/bin/oc-daily" "$BIN_DIR/oc-daily"

# Verify installation
if "$SHARE_DIR/bin/oc-daily" --version >/dev/null 2>&1; then
  echo "✓ Installed oc-daily to $BIN_DIR/oc-daily"
else
  echo "Error: Installation verification failed" >&2
  exit 1
fi

# Print PATH hint only when needed
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  echo ""
  echo "Add ~/.local/bin to your PATH to run 'oc-daily' anywhere:"
  # shellcheck disable=SC2016
  echo '  echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.bashrc && source ~/.bashrc'
fi