#!/usr/bin/env bash
set -euo pipefail
MODEL_ID="${MODEL_ID:-gemma4:e4b}"
MODEL_REF="${MODEL_REF:-ollama/${MODEL_ID}}"
CONFIG_FILE="${OPENCLAW_CONFIG:-$HOME/.openclaw/openclaw.json}"
SECURITY_STAMP="${OPENCLAW_SECURITY_STAMP:-$HOME/.openclaw/.gateway-security-ok}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARDENING_BATCH_FILE="${HARDENING_BATCH_FILE:-$SCRIPT_DIR/openclaw_hardening.batch.json}"
LOCAL_MEMORY_SEARCH_ENABLED="${OPENCLAW_ENABLE_LOCAL_MEMORY_SEARCH:-1}"

log() {
	printf '[INFO] %s\n' "$*"
}

pass() {
	printf '[PASS] %s\n' "$*"
}

warn() {
	printf '[WARN] %s\n' "$*"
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

ensure_memory_workspace_dir() {
	mkdir -p "$HOME/.openclaw/workspace/memory"
}

enable_local_memory_search() {
	if [[ "$LOCAL_MEMORY_SEARCH_ENABLED" != "1" ]]; then
		log "Skipping local memory search enablement (OPENCLAW_ENABLE_LOCAL_MEMORY_SEARCH=${LOCAL_MEMORY_SEARCH_ENABLED})"
		return 0
	fi

	log "Configuring local memory search"
	openclaw config set agents.defaults.memorySearch.provider local
	ensure_memory_workspace_dir

	if openclaw memory status --deep >/dev/null; then
		pass "Local memory search is ready"
	else
		warn "Local memory search could not be initialized yet. Re-run 'openclaw memory status --deep' after fixing node-llama-cpp."
	fi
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

enable_local_memory_search

if [[ -f "$CONFIG_FILE" ]]; then
	grep -n '"mode"\|"bind"\|"auth"\|"dmScope"\|"memorySearch"' "$CONFIG_FILE" || true
else
	fail "OpenClaw config not found at $CONFIG_FILE"
fi

rm -f "$SECURITY_STAMP"
pass "Phase 5 complete. Run scripts/05b_gateway_security_check.sh before starting gateway."
