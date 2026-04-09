#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${OPENCLAW_CONFIG:-$HOME/.openclaw/openclaw.json}"
SECURITY_STAMP="${OPENCLAW_SECURITY_STAMP:-$HOME/.openclaw/.gateway-security-ok}"
GATEWAY_URL="${OPENCLAW_GATEWAY_URL:-http://127.0.0.1:18789/}"
GATEWAY_START_TIMEOUT="${OPENCLAW_GATEWAY_START_TIMEOUT:-90}"
GATEWAY_PORT="${OPENCLAW_GATEWAY_PORT:-18789}"
AUTO_YES=0
ALLOW_NON_LOCALHOST=0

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

usage() {
	cat <<'USAGE'
Usage: bash scripts/06_start_gateway.sh [options]

Options:
	--yes                    Non-interactive start
	--allow-non-localhost    Allow bind values outside localhost (explicit opt-in)
	--help                   Show this help
USAGE
}

extract_bind() {
	sed -nE 's/.*"bind"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$CONFIG_FILE" | head -n 1
}

is_gateway_http_ready() {
	curl -fsS --max-time 3 "$GATEWAY_URL" >/dev/null 2>&1
}

is_gateway_port_listening() {
	ss -lnt 2>/dev/null | awk -v port=":${GATEWAY_PORT}" 'NR>1 && index($4, port) {found=1} END {exit(found ? 0 : 1)}'
}

wait_for_gateway_http() {
	local waited=0
	while ((waited < GATEWAY_START_TIMEOUT)); do
		if is_gateway_http_ready; then
			if (( waited > 0 )); then
				printf '\n'
			fi
			return 0
		fi
		if (( waited == 0 )); then
			printf '[INFO] Gateway warm-up in progress'
		fi
		printf '.'
		sleep 2
		waited=$((waited + 2))
		if (( waited % 10 == 0 )); then
			printf ' %ss/%ss\n' "$waited" "$GATEWAY_START_TIMEOUT"
		fi
	done

	if (( waited > 0 )); then
		printf '\n'
	fi

	return 1
}

while (($# > 0)); do
	case "$1" in
		--yes)
			AUTO_YES=1
			;;
		--allow-non-localhost)
			ALLOW_NON_LOCALHOST=1
			;;
		--help)
			usage
			exit 0
			;;
		*)
			fail "Unknown option: $1"
			;;
	esac
	shift
done

if ! command -v openclaw >/dev/null 2>&1; then
	ensure_openclaw_path || fail "openclaw command not found. Ensure ~/.npm-global/bin is in PATH."
fi
[[ -f "$CONFIG_FILE" ]] || fail "OpenClaw config not found at $CONFIG_FILE"
[[ -f "$SECURITY_STAMP" ]] || fail "Security gate stamp not found. Run scripts/05_harden_openclaw.sh and scripts/05b_gateway_security_check.sh first."

bind_value="$(extract_bind || true)"
if [[ -z "$bind_value" ]]; then
	fail "Unable to read bind value from OpenClaw config"
fi

if [[ "$ALLOW_NON_LOCALHOST" -eq 0 ]]; then
	if [[ ! "$bind_value" =~ ^(127\.0\.0\.1|localhost|::1|loopback)(:[0-9]+)?$ ]]; then
		fail "bind is ${bind_value}. Default flow requires localhost-only bind. Use --allow-non-localhost only after explicit hardening review."
	fi
fi

if [[ "$AUTO_YES" -eq 0 ]]; then
	printf 'Start OpenClaw gateway with bind=%s now? [y/N]: ' "$bind_value"
	read -r answer
	case "$answer" in
		y|Y|yes|YES)
			;;
		*)
			fail "Gateway start cancelled"
			;;
	esac
fi

	if is_gateway_http_ready; then
		pass "Gateway is already reachable at ${GATEWAY_URL}"
		openclaw gateway status || true
		pass "Phase 6 complete"
		exit 0
	fi

	if is_gateway_port_listening; then
		log "Gateway port ${GATEWAY_PORT} is already listening; waiting for HTTP readiness"
		if wait_for_gateway_http; then
			pass "Gateway is now reachable at ${GATEWAY_URL}"
			openclaw gateway status || true
			pass "Phase 6 complete"
			exit 0
		fi
	fi

	openclaw gateway status || true
	openclaw gateway start
	log "Waiting for gateway readiness at ${GATEWAY_URL} (timeout: ${GATEWAY_START_TIMEOUT}s)"

	if ! wait_for_gateway_http; then
		openclaw gateway status || true
		if command -v systemctl >/dev/null 2>&1; then
			systemctl --user status openclaw-gateway --no-pager | sed -n '1,80p' || true
		fi
		fail "Gateway did not become ready at ${GATEWAY_URL} within ${GATEWAY_START_TIMEOUT}s"
	fi

	openclaw gateway status || true
pass "Phase 6 complete"
