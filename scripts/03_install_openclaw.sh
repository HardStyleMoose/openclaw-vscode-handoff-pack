#!/usr/bin/env bash
set -euo pipefail
INSTALL_URL="${OPENCLAW_INSTALL_URL:-https://openclaw.ai/install.sh}"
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

get_openclaw_peer_dependency_version() {
	local global_modules=""

	global_modules="$(npm root -g 2>/dev/null || true)"
	[[ -n "$global_modules" && -f "$global_modules/openclaw/package.json" ]] || return 1

	node -e 'const pkg = require(process.argv[1]); process.stdout.write(((pkg.peerDependencies || {})["node-llama-cpp"]) || "");' \
		"$global_modules/openclaw/package.json"
}

install_local_memory_runtime() {
	local runtime_version=""

	if [[ "$LOCAL_MEMORY_SEARCH_ENABLED" != "1" ]]; then
		log "Skipping optional local memory runtime install (OPENCLAW_ENABLE_LOCAL_MEMORY_SEARCH=${LOCAL_MEMORY_SEARCH_ENABLED})"
		return 0
	fi

	runtime_version="$(get_openclaw_peer_dependency_version || true)"
	if [[ -z "$runtime_version" ]]; then
		warn "OpenClaw did not publish a node-llama-cpp peer dependency; skipping local memory runtime install"
		return 0
	fi

	log "Installing optional local memory runtime: node-llama-cpp@${runtime_version}"
	if npm i -g "node-llama-cpp@${runtime_version}"; then
		pass "Optional local memory runtime is ready"
	else
		warn "Local memory runtime install failed. Memory search will stay keyword-only until node-llama-cpp is installed."
	fi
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

install_local_memory_runtime

pass "Phase 3 complete"
