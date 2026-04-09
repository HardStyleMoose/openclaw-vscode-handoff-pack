#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TMP_DIR="$(mktemp -d)"
TMP_SELECTION_ENV="$TMP_DIR/model-selection.env"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

cat >"$TMP_SELECTION_ENV" <<'EOF'
SETUP_MODEL_ID='gemma4:e4b'
SETUP_MODEL_SOURCE='auto'
SETUP_RECOMMENDED_MODEL_ID='gemma4:e4b'
SETUP_ADVANCED_MODEL_ID='qwen2.5:14b'
SETUP_RECOMMENDATION_TIER='high-memory'
SETUP_DETECTED_RAM_MB='16384'
SETUP_DETECTED_DISK_MB='102400'
SETUP_DETECTED_CPU_CORES='8'
SETUP_DETECTED_GPU_VENDOR='nvidia'
SETUP_DETECTED_GPU_MEMORY_MB='8192'
SETUP_MIN_RAM_MB='4096'
SETUP_MIN_DISK_MB='12288'
SETUP_MEETS_MIN_RAM='true'
SETUP_MEETS_MIN_DISK='true'
EOF

printf '[INFO] Running advanced-option model picker dry-run smoke test\n'
printf '2\n' | SETUP_MODEL_SELECTION_ENV="$TMP_SELECTION_ENV" \
  bash "$REPO_ROOT/scripts/00_run_full_setup.sh" --dry-run-prompt --restart --skip-detect

if ! grep -q "SETUP_MODEL_ID='qwen2.5:14b'" "$TMP_SELECTION_ENV"; then
  printf '[FAIL] Expected advanced model id to be selected in smoke test\n' >&2
  exit 1
fi

if ! grep -q "SETUP_MODEL_SOURCE='interactive-advanced'" "$TMP_SELECTION_ENV"; then
  printf '[FAIL] Expected model source interactive-advanced in smoke test\n' >&2
  exit 1
fi

printf '[PASS] Advanced-option model picker smoke test passed\n'