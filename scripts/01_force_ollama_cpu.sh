#!/usr/bin/env bash
set -euo pipefail
OLLAMA_API_URL="${OLLAMA_API_URL:-http://127.0.0.1:11434/api/version}"
WAIT_SECONDS="${WAIT_SECONDS:-90}"
SERVICE_WAIT_SECONDS="${SERVICE_WAIT_SECONDS:-30}"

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
	fail "sudo is required"
fi

if ! command -v curl >/dev/null 2>&1; then
	fail "curl is required"
fi

if ! systemctl list-unit-files --type=service | grep -q '^ollama\.service'; then
	fail "ollama.service is not installed"
fi

if ! sudo -n true 2>/dev/null; then
	log "Priming sudo credentials (you may be prompted once)"
	sudo -v
fi

log "Writing CPU-only override for Ollama"
sudo mkdir -p /etc/systemd/system/ollama.service.d
sudo tee /etc/systemd/system/ollama.service.d/override.conf >/dev/null <<'EOT'
[Service]
Environment="CUDA_VISIBLE_DEVICES=-1"
Environment="OLLAMA_LLM_LIBRARY=cpu"
EOT

log "Reloading systemd and restarting Ollama"
sudo systemctl daemon-reload
sudo systemctl restart ollama

log "Validating service configuration"
systemctl cat ollama --no-pager

start_service_time="$(date +%s)"
while true; do
	if systemctl is-active --quiet ollama; then
		break
	fi

	now="$(date +%s)"
	if (( now - start_service_time >= SERVICE_WAIT_SECONDS )); then
		sudo systemctl status ollama --no-pager || true
		journalctl -u ollama -n 80 --no-pager || true
		fail "ollama.service did not reach active state within ${SERVICE_WAIT_SECONDS} seconds"
	fi

	sleep 2
done

sudo systemctl status ollama --no-pager || true

log "Waiting for Ollama API readiness"
start_time="$(date +%s)"
while true; do
	if curl -fsS --max-time 5 "$OLLAMA_API_URL" >/dev/null 2>&1; then
		break
	fi

	now="$(date +%s)"
	if (( now - start_time >= WAIT_SECONDS )); then
		fail "Ollama API did not become healthy within ${WAIT_SECONDS} seconds"
	fi

	sleep 2
done

pass "Phase 1 complete"
