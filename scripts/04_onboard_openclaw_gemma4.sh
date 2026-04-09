#!/usr/bin/env bash
set -euo pipefail
OLLAMA_BASE_URL="${OLLAMA_BASE_URL:-http://127.0.0.1:11434}"
MODEL_ID="${MODEL_ID:-gemma4:e4b}"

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

log "Onboarding OpenClaw to local Ollama model"
openclaw onboard --non-interactive \
	--mode local \
	--auth-choice ollama \
	--custom-base-url "$OLLAMA_BASE_URL" \
	--custom-model-id "$MODEL_ID" \
	--install-daemon \
	--skip-ui \
	--skip-skills \
	--skip-search \
	--skip-channels \
	--skip-health \
	--accept-risk

log "Validating onboarded models"
models_output="$(openclaw models list)"
printf '%s\n' "$models_output"
printf '%s\n' "$models_output" | grep -Fq "$MODEL_ID" || fail "Expected model not found in OpenClaw models list: $MODEL_ID"

pass "Phase 4 complete"
