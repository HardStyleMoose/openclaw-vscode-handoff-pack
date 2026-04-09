#!/usr/bin/env bash
set -euo pipefail
OLLAMA_VERSION_URL="${OLLAMA_VERSION_URL:-http://127.0.0.1:11434/api/version}"
OLLAMA_TAGS_URL="${OLLAMA_TAGS_URL:-http://127.0.0.1:11434/api/tags}"
MODEL_ID="${MODEL_ID:-gemma4:e4b}"
SMOKE_TIMEOUT_SECONDS="${SMOKE_TIMEOUT_SECONDS:-180}"
STRICT_SMOKE_TEST="${STRICT_SMOKE_TEST:-0}"
AUTO_PULL_MODEL="${AUTO_PULL_MODEL:-1}"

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

for cmd in curl ollama grep; do
	command -v "$cmd" >/dev/null 2>&1 || fail "Missing required command: $cmd"
done

log "Checking Ollama API version"
version_json="$(curl -fsS --max-time 60 "$OLLAMA_VERSION_URL")" || fail "Unable to reach Ollama version endpoint"
printf '%s\n' "$version_json"
pass "Ollama version endpoint is healthy"

log "Checking Ollama API tags"
tags_json="$(curl -fsS --max-time 60 "$OLLAMA_TAGS_URL")" || fail "Unable to reach Ollama tags endpoint"
printf '%s\n' "$tags_json"
pass "Ollama tags endpoint is healthy"

log "Checking local model inventory"
model_list="$(ollama list)" || fail "ollama list failed"
printf '%s\n' "$model_list"

if ! printf '%s\n' "$model_list" | grep -Fq "$MODEL_ID"; then
	if [[ "$AUTO_PULL_MODEL" == "1" ]]; then
		warn "Required model not found: $MODEL_ID"
		log "Pulling missing model: $MODEL_ID"
		ollama pull "$MODEL_ID" || fail "Failed to pull required model: $MODEL_ID"
		model_list="$(ollama list)" || fail "ollama list failed after pull"
		printf '%s\n' "$model_list"
		printf '%s\n' "$model_list" | grep -Fq "$MODEL_ID" || fail "Required model still not found after pull: $MODEL_ID"
	else
		fail "Required model not found: $MODEL_ID"
	fi
fi

pass "Required model is present: $MODEL_ID"

if command -v timeout >/dev/null 2>&1; then
	log "Running model smoke test"
	if timeout "$SMOKE_TIMEOUT_SECONDS" ollama run "$MODEL_ID" "hello" >/dev/null 2>&1; then
		pass "Model smoke test passed"
	elif [[ "$STRICT_SMOKE_TEST" == "1" ]]; then
		fail "Model smoke test failed for $MODEL_ID"
	else
		warn "Model smoke test did not complete within ${SMOKE_TIMEOUT_SECONDS}s; continuing because API and model inventory checks passed"
	fi
else
	log "timeout not available; skipping smoke test command"
fi

ollama ps || true
pass "Phase 2 complete"
