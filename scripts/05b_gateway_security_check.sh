#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${OPENCLAW_CONFIG:-$HOME/.openclaw/openclaw.json}"
SECURITY_STAMP="${OPENCLAW_SECURITY_STAMP:-$HOME/.openclaw/.gateway-security-ok}"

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

ensure_openclaw_path() {
  local prefix=""
  local bin_dir=""

  prefix="$(npm config get prefix 2>/dev/null || true)"
  for bin_dir in "$HOME/.npm-global/bin" "$HOME/.local/bin" "${prefix%/}/bin"; do
    [[ -n "$bin_dir" && -d "$bin_dir" ]] || continue
    if [[ -x "$bin_dir/openclaw" ]]; then
      export PATH="$bin_dir:$PATH"
      return 0
    fi
  done

  return 1
}

extract_json_string() {
  local key="$1"
  sed -nE "s/.*\"${key}\"[[:space:]]*:[[:space:]]*\"([^\"]+)\".*/\1/p" "$CONFIG_FILE" | head -n 1
}

if ! command -v openclaw >/dev/null 2>&1; then
  ensure_openclaw_path || fail "openclaw command not found. Ensure ~/.npm-global/bin is in PATH."
fi
[[ -f "$CONFIG_FILE" ]] || fail "OpenClaw config not found at $CONFIG_FILE"

log "Running OpenClaw security audits"
openclaw security audit
openclaw security audit --deep
pass "OpenClaw security audits completed"

bind_value="$(extract_json_string bind || true)"
auth_value="$(extract_json_string auth || true)"
mode_value="$(extract_json_string mode || true)"
dm_scope_value="$(extract_json_string dmScope || true)"

log "Current OpenClaw config values"
printf '  bind=%s\n' "${bind_value:-<missing>}"
printf '  auth=%s\n' "${auth_value:-<missing>}"
printf '  mode=%s\n' "${mode_value:-<missing>}"
printf '  dmScope=%s\n' "${dm_scope_value:-<missing>}"

if [[ -z "$bind_value" ]]; then
  fail "Missing bind in OpenClaw config. Keep bind set to 127.0.0.1 for the default secure flow."
fi

if [[ "$bind_value" =~ ^(127\.0\.0\.1|localhost|::1|loopback)(:[0-9]+)?$ ]]; then
  pass "Gateway bind is localhost-only"
else
  fail "Unsafe bind value detected (${bind_value}). Default setup requires localhost-only binding."
fi

if [[ -n "$auth_value" ]]; then
  case "${auth_value,,}" in
    none|disabled|off|false)
      fail "OpenClaw auth appears disabled (${auth_value}). Re-run hardening before starting gateway."
      ;;
    *)
      pass "OpenClaw auth setting is present (${auth_value})"
      ;;
  esac
else
  log "No explicit auth key found in config; continuing because security audits passed"
fi

mkdir -p "$(dirname "$SECURITY_STAMP")"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "$SECURITY_STAMP"
pass "Gateway security gate passed"
