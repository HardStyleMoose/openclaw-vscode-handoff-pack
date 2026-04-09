#!/usr/bin/env bash
set -euo pipefail
MODEL_ID="${MODEL_ID:-gemma4:e4b}"
MODEL_REF="${MODEL_REF:-ollama/${MODEL_ID}}"
CONFIG_FILE="${OPENCLAW_CONFIG:-$HOME/.openclaw/openclaw.json}"
SECURITY_STAMP="${OPENCLAW_SECURITY_STAMP:-$HOME/.openclaw/.gateway-security-ok}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARDENING_BATCH_FILE="${HARDENING_BATCH_FILE:-$SCRIPT_DIR/openclaw_hardening.batch.json}"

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

if ! command -v openclaw >/dev/null 2>&1; then
	ensure_openclaw_path || fail "openclaw command not found. Ensure ~/.npm-global/bin is in PATH."
fi

log "Running OpenClaw repair and token generation"
openclaw doctor --repair --yes
openclaw doctor --generate-gateway-token

if [[ -f "$HARDENING_BATCH_FILE" ]]; then
	log "Applying hardened config defaults"
	openclaw config set --batch-file "$HARDENING_BATCH_FILE"
else
	log "Hardening batch file not found at $HARDENING_BATCH_FILE; skipping config batch"
fi

log "Running OpenClaw security audits"
openclaw security audit
openclaw security audit --deep
openclaw security audit --fix

log "Pinning OpenClaw model"
openclaw models set "$MODEL_REF"
openclaw models list

if [[ -f "$CONFIG_FILE" ]]; then
	grep -n '"mode"\|"bind"\|"auth"\|"dmScope"' "$CONFIG_FILE" || true
else
	fail "OpenClaw config not found at $CONFIG_FILE"
fi

rm -f "$SECURITY_STAMP"
pass "Phase 5 complete. Run scripts/05b_gateway_security_check.sh before starting gateway."
