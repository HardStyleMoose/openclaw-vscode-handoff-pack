#!/usr/bin/env bash
set -euo pipefail

MODEL_ID="${MODEL_ID:-gemma4:e4b}"
OLLAMA_API_URL="${OLLAMA_API_URL:-http://127.0.0.1:11434/api/version}"
WAIT_SECONDS="${WAIT_SECONDS:-15}"
ENFORCE_MIN_SPECS="${ENFORCE_MIN_SPECS:-0}"

log() {
  printf '[INFO] %s\n' "$*"
}

warn() {
  printf '[WARN] %s\n' "$*"
}

pass() {
  printf '[PASS] %s\n' "$*"
}

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing required command: $cmd"
  pass "Found command: $cmd"
}

log "OpenClaw preflight starting"
log "Target model for this run: ${MODEL_ID}"

if [[ -n "${SETUP_DETECTED_RAM_MB:-}" || -n "${SETUP_DETECTED_DISK_MB:-}" ]]; then
  log "Detected machine profile: RAM=${SETUP_DETECTED_RAM_MB:-unknown} MB, disk=${SETUP_DETECTED_DISK_MB:-unknown} MB, GPU=${SETUP_DETECTED_GPU_VENDOR:-unknown}"
fi

if [[ "${SETUP_MEETS_MIN_RAM:-true}" != "true" ]]; then
  if [[ "$ENFORCE_MIN_SPECS" == "1" ]]; then
    fail "Detected RAM is below minimum recommendation (${SETUP_DETECTED_RAM_MB:-unknown} MB < ${SETUP_MIN_RAM_MB:-unknown} MB)."
  fi
  warn "Detected RAM is below minimum recommendation; setup may be slow or unstable"
fi

if [[ "${SETUP_MEETS_MIN_DISK:-true}" != "true" ]]; then
  if [[ "$ENFORCE_MIN_SPECS" == "1" ]]; then
    fail "Detected disk free is below minimum recommendation (${SETUP_DETECTED_DISK_MB:-unknown} MB < ${SETUP_MIN_DISK_MB:-unknown} MB)."
  fi
  warn "Detected disk free is below minimum recommendation; model pull may fail"
fi

[[ "$(uname -s)" == "Linux" ]] || fail "This script must run inside Linux (Remote-WSL Ubuntu)."
pass "Linux shell detected"

if [[ -z "${WSL_DISTRO_NAME:-}" ]] && ! grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
  fail "WSL environment not detected. Reopen this repository in VS Code Remote - WSL."
fi
pass "WSL environment detected"

require_cmd systemctl
if [[ "$(ps -p 1 -o comm= 2>/dev/null || true)" != "systemd" ]]; then
  fail "systemd is not PID 1. Ensure /etc/wsl.conf has [boot] systemd=true and restart WSL."
fi
pass "systemd is active"

if [[ -f /etc/wsl.conf ]]; then
  if grep -Eq '^\s*systemd\s*=\s*true\s*$' /etc/wsl.conf; then
    pass "/etc/wsl.conf enables systemd"
  else
    fail "/etc/wsl.conf exists but does not enable systemd=true"
  fi
else
  fail "/etc/wsl.conf not found; create it with [boot] systemd=true and restart WSL."
fi

require_cmd sudo
if ! sudo -n true 2>/dev/null; then
  log "Priming sudo credentials (you may be prompted once)"
  sudo -v || fail "sudo credential priming failed"
fi
pass "sudo is ready"

if command -v ufw >/dev/null 2>&1; then
  ufw_status="$(sudo ufw status 2>/dev/null | head -n 1 || true)"
  if [[ "$ufw_status" == "Status: active" ]]; then
    log "UFW is active; ensuring localhost access for Ollama and OpenClaw ports"
    sudo ufw allow in from 127.0.0.1 to any port 11434 proto tcp >/dev/null 2>&1 || true
    sudo ufw allow in from 127.0.0.1 to any port 18789 proto tcp >/dev/null 2>&1 || true
    pass "UFW localhost rules ensured (11434, 18789)"
  else
    log "UFW is not active; skipping UFW localhost rule checks"
  fi
fi

for cmd in bash curl grep sed awk ss ollama; do
  require_cmd "$cmd"
done

if ! systemctl list-unit-files --type=service | grep -q '^ollama\.service'; then
  fail "ollama.service is not installed"
fi
pass "ollama.service is installed"

if ! systemctl is-enabled ollama >/dev/null 2>&1; then
  log "ollama.service is not enabled; enabling it now"
  sudo systemctl enable ollama >/dev/null
fi
pass "ollama.service is enabled"

if ! systemctl is-active --quiet ollama; then
  log "ollama.service is not active; starting it now"
  sudo systemctl start ollama
fi
pass "ollama.service is running"

log "Waiting for Ollama API readiness"
start_time="$(date +%s)"
api_ready=0
while true; do
  if curl -fsS --max-time 5 "$OLLAMA_API_URL" >/dev/null; then
    api_ready=1
    break
  fi

  now="$(date +%s)"
  if (( now - start_time >= WAIT_SECONDS )); then
    break
  fi

  sleep 2
done

if [[ "$api_ready" -eq 1 ]]; then
  pass "Ollama API is reachable"
else
  warn "Ollama API is not ready yet. Continuing so phase 1 can apply CPU override and restart."
fi

log "Checking model availability for ${MODEL_ID}"
if [[ "$api_ready" -eq 1 ]]; then
  if ! model_list="$(ollama list 2>/dev/null)"; then
    warn "Unable to query model list from Ollama in preflight. Phase 2 will validate model visibility."
  elif ! printf '%s\n' "$model_list" | grep -Fq "${MODEL_ID}"; then
    warn "Model ${MODEL_ID} not found in preflight. Pull it with: ollama pull ${MODEL_ID}"
  else
    pass "Model ${MODEL_ID} is available"
  fi
else
  warn "Skipping model list check because Ollama API is not reachable yet"
fi

pass "Preflight complete. Continue with phase scripts or run scripts/00_run_full_setup.sh"
