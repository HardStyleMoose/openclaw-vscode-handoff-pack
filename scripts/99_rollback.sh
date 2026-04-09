#!/usr/bin/env bash
set -euo pipefail

log() {
  printf '[INFO] %s\n' "$*"
}

pass() {
  printf '[PASS] %s\n' "$*"
}

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

if ! command -v sudo >/dev/null 2>&1; then
  fail "sudo is required for rollback"
fi

if ! sudo -n true 2>/dev/null; then
  log "Priming sudo credentials (you may be prompted once)"
  sudo -v
fi

log "Stopping OpenClaw and Ollama services if present"
sudo systemctl stop openclaw 2>/dev/null || true
sudo systemctl disable openclaw 2>/dev/null || true
sudo systemctl stop ollama 2>/dev/null || true

log "Removing OpenClaw and Ollama local state"
rm -rf "$HOME/.openclaw"
rm -rf "$HOME/.ollama"

log "Removing Ollama CPU override"
sudo rm -f /etc/systemd/system/ollama.service.d/override.conf
sudo rmdir /etc/systemd/system/ollama.service.d 2>/dev/null || true
sudo systemctl daemon-reload

if command -v openclaw >/dev/null 2>&1; then
  log "Attempting to remove OpenClaw binary from user path"
  openclaw_bin="$(command -v openclaw)"
  rm -f "$openclaw_bin" || true
fi

pass "Rollback completed. Reinstall with scripts/00_run_full_setup.sh when ready"
