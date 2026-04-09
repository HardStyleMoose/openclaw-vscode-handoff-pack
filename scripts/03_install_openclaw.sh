#!/usr/bin/env bash
set -euo pipefail
INSTALL_URL="${OPENCLAW_INSTALL_URL:-https://openclaw.ai/install.sh}"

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

command -v curl >/dev/null 2>&1 || fail "curl is required"

log "Installing OpenClaw from official installer"
OPENCLAW_NO_PROMPT=1 OPENCLAW_NO_ONBOARD=1 curl -fsSL "$INSTALL_URL" | bash -s -- --no-onboard

if ! command -v openclaw >/dev/null 2>&1; then
	ensure_openclaw_path || fail "openclaw command was not found after install. Add ~/.npm-global/bin to PATH."
fi

openclaw --help >/dev/null
openclaw_path="$(command -v openclaw)"
printf '[INFO] OpenClaw binary: %s\n' "$openclaw_path"

pass "Phase 3 complete"
