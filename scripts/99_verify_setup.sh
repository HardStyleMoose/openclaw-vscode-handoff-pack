#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

MODEL_ID="${MODEL_ID:-${SETUP_MODEL_ID:-gemma4:e4b}}"
OLLAMA_VERSION_URL="${OLLAMA_VERSION_URL:-http://127.0.0.1:11434/api/version}"
GATEWAY_URL="${OPENCLAW_GATEWAY_URL:-http://127.0.0.1:18789/}"
SECURITY_STAMP="${OPENCLAW_SECURITY_STAMP:-$HOME/.openclaw/.gateway-security-ok}"
BRIDGE_STAMP="${OPENCLAW_WINDOWS_BRIDGE_STAMP:-$REPO_ROOT/.security/windows-bridge-health.json}"
REPORT_PATH="${SETUP_VALIDATION_REPORT:-$REPO_ROOT/.security/setup-validation-report.json}"
REQUIRE_GATEWAY="${REQUIRE_GATEWAY:-1}"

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

for cmd in curl ollama; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing required command: $cmd"
done

if ! command -v openclaw >/dev/null 2>&1; then
  if [[ -x "$HOME/.npm-global/bin/openclaw" ]]; then
    export PATH="$HOME/.npm-global/bin:$PATH"
  fi
fi

check_ollama_api=false
check_model_present=false
check_openclaw_cli=false
check_memory_embeddings=false
check_security_stamp=false
check_gateway=false
check_bridge_stamp=false

if curl -fsS --max-time 8 "$OLLAMA_VERSION_URL" >/dev/null 2>&1; then
  check_ollama_api=true
  pass "Ollama API is reachable"
else
  warn "Ollama API is not reachable at $OLLAMA_VERSION_URL"
fi

if ollama list 2>/dev/null | grep -Fq "$MODEL_ID"; then
  check_model_present=true
  pass "Model is present: $MODEL_ID"
else
  warn "Model is missing: $MODEL_ID"
fi

if command -v openclaw >/dev/null 2>&1; then
  if openclaw --help >/dev/null 2>&1; then
    check_openclaw_cli=true
    pass "OpenClaw CLI is available"
  else
    warn "OpenClaw CLI command exists but returned an error"
  fi
else
  warn "OpenClaw CLI is not available in PATH"
fi

if [[ "$check_openclaw_cli" == "true" ]]; then
  if memory_status_json="$(openclaw memory status --deep --json 2>/dev/null)" && printf '%s' "$memory_status_json" | node -e 'let data = ""; process.stdin.on("data", (chunk) => data += chunk); process.stdin.on("end", () => { try { const payload = JSON.parse(data); const entry = Array.isArray(payload) ? payload[0] : payload; process.exit(entry && entry.embeddingProbe && entry.embeddingProbe.ok ? 0 : 1); } catch (error) { process.exit(1); } });'; then
    check_memory_embeddings=true
    pass "Memory embeddings are ready"
  else
    warn "Memory embeddings are not ready"
  fi
fi

if [[ -f "$SECURITY_STAMP" ]]; then
  check_security_stamp=true
  pass "Gateway security stamp exists"
else
  warn "Gateway security stamp is missing: $SECURITY_STAMP"
fi

if [[ "$REQUIRE_GATEWAY" == "1" ]]; then
  if curl -fsS --max-time 8 "$GATEWAY_URL" >/dev/null 2>&1; then
    check_gateway=true
    pass "Gateway is reachable: $GATEWAY_URL"
  else
    warn "Gateway is not reachable at $GATEWAY_URL"
  fi
else
  check_gateway=true
  log "Gateway check skipped by REQUIRE_GATEWAY=0"
fi

if [[ -f "$BRIDGE_STAMP" ]]; then
  check_bridge_stamp=true
  pass "Windows bridge stamp exists"
else
  warn "Windows bridge stamp not found (ok if you never ran Windows connectivity helper)"
fi

failed_checks=0
for check in \
  "$check_ollama_api" \
  "$check_model_present" \
  "$check_openclaw_cli" \
  "$check_memory_embeddings" \
  "$check_security_stamp" \
  "$check_gateway"; do
  if [[ "$check" != "true" ]]; then
    failed_checks=$((failed_checks + 1))
  fi
done

status="pass"
if (( failed_checks > 0 )); then
  status="fail"
fi

mkdir -p "$(dirname "$REPORT_PATH")"
cat >"$REPORT_PATH" <<EOF
{
  "schemaVersion": "1.0.0",
  "generatedAtUtc": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "status": "${status}",
  "modelId": "${MODEL_ID}",
  "checks": {
    "ollamaApi": ${check_ollama_api},
    "modelPresent": ${check_model_present},
    "openclawCli": ${check_openclaw_cli},
    "memoryEmbeddings": ${check_memory_embeddings},
    "securityStamp": ${check_security_stamp},
    "gateway": ${check_gateway},
    "windowsBridgeStamp": ${check_bridge_stamp}
  },
  "failedChecks": ${failed_checks}
}
EOF

log "Validation report written: $REPORT_PATH"
if [[ "$status" == "pass" ]]; then
  pass "Setup validation passed"
  exit 0
fi

fail "Setup validation failed (${failed_checks} required checks did not pass)"
