#!/usr/bin/env bash
set -euo pipefail

REPO="${OC_DAILY_REPO:-FarhanTausif/oc-daily}"
BRANCH="${OC_DAILY_BRANCH:-main}"
SHARE_DIR="$HOME/.local/share/oc-daily"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$SHARE_DIR" "$BIN_DIR"

SCRIPT_DIR="$(pwd)"
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -d "$SCRIPT_DIR/bin" && -d "$SCRIPT_DIR/lib" ]]; then
  echo "Installing oc-daily from local directory..."
  rm -rf "${SHARE_DIR:?}/bin" "${SHARE_DIR:?}/lib"
  cp -R "$SCRIPT_DIR/bin" "$SCRIPT_DIR/lib" "$SHARE_DIR/"
else
  echo "Downloading oc-daily from https://github.com/${REPO} (${BRANCH})..."
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  curl -fsSL "https://github.com/${REPO}/archive/refs/heads/${BRANCH}.tar.gz" -o "$TMP_DIR/oc-daily.tar.gz"
  tar -xzf "$TMP_DIR/oc-daily.tar.gz" -C "$TMP_DIR"
  EXTRACTED_DIR="$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  rm -rf "${SHARE_DIR:?}/bin" "${SHARE_DIR:?}/lib"
  cp -R "$EXTRACTED_DIR/bin" "$EXTRACTED_DIR/lib" "$SHARE_DIR/"
fi

chmod +x "$SHARE_DIR/bin/oc-daily"
ln -sf "$SHARE_DIR/bin/oc-daily" "$BIN_DIR/oc-daily"

echo "✓ Installed oc-daily to $BIN_DIR/oc-daily"
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  echo ""
  echo "Add ~/.local/bin to your PATH to run 'oc-daily' anywhere:"
  # shellcheck disable=SC2016
  echo '  echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.bashrc && source ~/.bashrc'
fi
