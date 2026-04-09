#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
AUTO_YES=0
SKIP_GATEWAY=0
SKIP_DETECT=0
RESTART_SETUP=0
RESUME_FROM_INDEX=""
PROMPT_MODEL_CHOICE=1
DRY_RUN_PROMPT=0

STATE_DIR="${SETUP_STATE_DIR:-$REPO_ROOT/.security/setup-state}"
STATE_FILE="${SETUP_STATE_FILE:-$STATE_DIR/progress.env}"
MODEL_SELECTION_ENV="${SETUP_MODEL_SELECTION_ENV:-$REPO_ROOT/.security/model-selection.env}"
RESUME_INDEX=1
CURRENT_INDEX=0
TOTAL_PHASES=0

log() {
  printf '[INFO] %s\n' "$*"
}

warn() {
  printf '[WARN] %s\n' "$*"
}

pass() {
  printf '[PASS] %s\n' "$*"
}

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'USAGE'
Usage: bash scripts/00_run_full_setup.sh [options]

Options:
  --yes                 Non-interactive mode; do not prompt before starting gateway
  --skip-gateway        Complete install/hardening but do not start gateway
  --skip-detect         Skip hardware detection and recommendation stage
  --resume-from <n>     Resume at phase index n (1-based)
  --restart             Ignore previous setup state and start from phase 1
  --no-model-prompt     Disable interactive model picker in guided mode
  --dry-run-prompt      Run detection + model selection only; skip setup phases
  --help                Show this help
USAGE
}

persist_state() {
  local completed_index="$1"
  local completed_phase="$2"
  mkdir -p "$STATE_DIR"
  cat >"$STATE_FILE" <<EOF
SETUP_LAST_COMPLETED_INDEX='${completed_index}'
SETUP_LAST_COMPLETED_PHASE='${completed_phase}'
SETUP_LAST_UPDATED='$(date -u +"%Y-%m-%dT%H:%M:%SZ")'
SETUP_SELECTED_MODEL='${MODEL_ID:-unknown}'
EOF
}

load_resume_state() {
  if [[ "$RESTART_SETUP" -eq 1 ]]; then
    rm -f "$STATE_FILE"
    RESUME_INDEX=1
    return
  fi

  if [[ -n "$RESUME_FROM_INDEX" ]]; then
    RESUME_INDEX="$RESUME_FROM_INDEX"
    return
  fi

  if [[ -f "$STATE_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$STATE_FILE"
    if [[ -n "${SETUP_LAST_COMPLETED_INDEX:-}" ]]; then
      RESUME_INDEX=$((SETUP_LAST_COMPLETED_INDEX + 1))
      log "Resuming setup from phase index ${RESUME_INDEX} (last completed: ${SETUP_LAST_COMPLETED_PHASE:-unknown})"
    fi
  fi
}

load_model_selection() {
  if [[ -f "$MODEL_SELECTION_ENV" ]]; then
    # shellcheck disable=SC1090
    source "$MODEL_SELECTION_ENV"
  fi

  MODEL_ID="${MODEL_ID:-${SETUP_MODEL_ID:-gemma4:e4b}}"
  MODEL_REF="${MODEL_REF:-ollama/${MODEL_ID}}"
  export MODEL_ID MODEL_REF SETUP_MODEL_ID="$MODEL_ID" SETUP_MODEL_SELECTION_ENV="$MODEL_SELECTION_ENV"

  log "Model selection: ${MODEL_ID} (source: ${SETUP_MODEL_SOURCE:-default})"
  if [[ -n "${SETUP_RECOMMENDATION_TIER:-}" ]]; then
    log "Recommendation tier: ${SETUP_RECOMMENDATION_TIER}"
  fi
  if [[ "${SETUP_MEETS_MIN_RAM:-true}" != "true" ]]; then
    warn "Detected RAM is below recommended minimum (${SETUP_DETECTED_RAM_MB:-unknown} MB < ${SETUP_MIN_RAM_MB:-unknown} MB)"
  fi
  if [[ "${SETUP_MEETS_MIN_DISK:-true}" != "true" ]]; then
    warn "Detected disk free space is below recommendation (${SETUP_DETECTED_DISK_MB:-unknown} MB < ${SETUP_MIN_DISK_MB:-unknown} MB)"
  fi
}

persist_model_selection_env() {
  mkdir -p "$(dirname "$MODEL_SELECTION_ENV")"
  cat >"$MODEL_SELECTION_ENV" <<EOF
SETUP_MODEL_ID='${SETUP_MODEL_ID:-$MODEL_ID}'
SETUP_MODEL_SOURCE='${SETUP_MODEL_SOURCE:-auto}'
SETUP_RECOMMENDED_MODEL_ID='${SETUP_RECOMMENDED_MODEL_ID:-$MODEL_ID}'
SETUP_ADVANCED_MODEL_ID='${SETUP_ADVANCED_MODEL_ID:-$MODEL_ID}'
SETUP_RECOMMENDATION_TIER='${SETUP_RECOMMENDATION_TIER:-balanced}'
SETUP_DETECTED_RAM_MB='${SETUP_DETECTED_RAM_MB:-unknown}'
SETUP_DETECTED_DISK_MB='${SETUP_DETECTED_DISK_MB:-unknown}'
SETUP_DETECTED_CPU_CORES='${SETUP_DETECTED_CPU_CORES:-unknown}'
SETUP_DETECTED_GPU_VENDOR='${SETUP_DETECTED_GPU_VENDOR:-unknown}'
SETUP_DETECTED_GPU_MEMORY_MB='${SETUP_DETECTED_GPU_MEMORY_MB:-unknown}'
SETUP_MIN_RAM_MB='${SETUP_MIN_RAM_MB:-unknown}'
SETUP_MIN_DISK_MB='${SETUP_MIN_DISK_MB:-unknown}'
SETUP_MEETS_MIN_RAM='${SETUP_MEETS_MIN_RAM:-true}'
SETUP_MEETS_MIN_DISK='${SETUP_MEETS_MIN_DISK:-true}'
EOF
}

prompt_for_model_choice() {
  local recommended="${SETUP_RECOMMENDED_MODEL_ID:-$MODEL_ID}"
  local advanced="${SETUP_ADVANCED_MODEL_ID:-$recommended}"
  local current="$MODEL_ID"
  local choice=""
  local custom_model=""

  if (( RESUME_INDEX > 4 )); then
    log "Model picker skipped because resume index is ${RESUME_INDEX} (> 4); keeping model ${MODEL_ID}. Use --restart to change model safely."
    return
  fi

  printf '\n[INFO] Model choice\n'
  printf '  1) Recommended: %s\n' "$recommended"
  printf '  2) Advanced:    %s\n' "$advanced"
  printf '  3) Keep current: %s\n' "$current"
  printf '  4) Custom model id\n'
  printf 'Choose [1/2/3/4] (default 1): '
  read -r choice

  case "${choice:-1}" in
    1)
      MODEL_ID="$recommended"
      SETUP_MODEL_SOURCE="interactive-recommended"
      ;;
    2)
      MODEL_ID="$advanced"
      SETUP_MODEL_SOURCE="interactive-advanced"
      ;;
    3)
      MODEL_ID="$current"
      SETUP_MODEL_SOURCE="interactive-current"
      ;;
    4)
      printf 'Enter custom Ollama model id (example: gemma4:e4b): '
      read -r custom_model
      [[ -n "$custom_model" ]] || fail "Custom model id cannot be empty"
      MODEL_ID="$custom_model"
      SETUP_MODEL_SOURCE="interactive-custom"
      ;;
    *)
      fail "Invalid model choice option: ${choice}"
      ;;
  esac

  SETUP_MODEL_ID="$MODEL_ID"
  MODEL_REF="ollama/${MODEL_ID}"
  export MODEL_ID MODEL_REF SETUP_MODEL_ID SETUP_MODEL_SOURCE
  persist_model_selection_env
  log "Model confirmed: ${MODEL_ID} (source: ${SETUP_MODEL_SOURCE})"
}

load_repo_env() {
  local env_file="$REPO_ROOT/.env"
  if [[ -f "$env_file" ]]; then
    log "Loading local configuration from .env"
    set -a
    # shellcheck disable=SC1090
    source "$env_file"
    set +a
  fi
}

run_phase() {
  local phase="$1"
  local eta="$2"
  local script="$3"
  shift 3

  CURRENT_INDEX=$((CURRENT_INDEX + 1))
  if (( CURRENT_INDEX < RESUME_INDEX )); then
    log "[${CURRENT_INDEX}/${TOTAL_PHASES}] Skipping already completed phase: ${phase}"
    return
  fi

  log "[${CURRENT_INDEX}/${TOTAL_PHASES}] ${phase} (est: ${eta})"
  printf '+ bash %s' "$script"
  for arg in "$@"; do
    printf ' %s' "$arg"
  done
  printf '\n'
  bash "$script" "$@"
  persist_state "$CURRENT_INDEX" "$phase"
  pass "$phase passed"
}

while (($# > 0)); do
  case "$1" in
    --yes)
      AUTO_YES=1
      ;;
    --skip-gateway)
      SKIP_GATEWAY=1
      ;;
    --skip-detect)
      SKIP_DETECT=1
      ;;
    --resume-from)
      shift
      [[ -n "${1:-}" && "${1:-}" =~ ^[0-9]+$ ]] || fail "--resume-from requires a numeric phase index"
      RESUME_FROM_INDEX="$1"
      ;;
    --restart)
      RESTART_SETUP=1
      ;;
    --no-model-prompt)
      PROMPT_MODEL_CHOICE=0
      ;;
    --dry-run-prompt)
      DRY_RUN_PROMPT=1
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

load_repo_env
load_resume_state

TOTAL_PHASES=7
if [[ "$SKIP_DETECT" -eq 0 ]]; then
  TOTAL_PHASES=$((TOTAL_PHASES + 1))
fi
if [[ "$SKIP_GATEWAY" -eq 0 ]]; then
  TOTAL_PHASES=$((TOTAL_PHASES + 1))
fi

if [[ "$SKIP_DETECT" -eq 0 ]]; then
  run_phase "Phase D: Detect hardware and recommend model" "10-20s" "$SCRIPT_DIR/00_detect_hardware.sh" --write-env
fi

load_model_selection

if [[ "$AUTO_YES" -eq 0 && "$PROMPT_MODEL_CHOICE" -eq 1 ]]; then
  prompt_for_model_choice
elif [[ "$DRY_RUN_PROMPT" -eq 1 ]]; then
  if [[ "$PROMPT_MODEL_CHOICE" -eq 0 ]]; then
    log "Dry-run prompt mode: model picker disabled by --no-model-prompt; keeping ${MODEL_ID}"
  elif [[ "$AUTO_YES" -eq 1 ]]; then
    log "Dry-run prompt mode with --yes: no interactive picker shown; keeping ${MODEL_ID}"
  fi
fi

if [[ "$DRY_RUN_PROMPT" -eq 1 ]]; then
  log "Dry-run prompt mode complete. No setup phases executed."
  pass "Model selection dry-run passed"
  exit 0
fi

run_phase "Phase 0: Preflight" "10-30s" "$SCRIPT_DIR/00_preflight_check.sh"
run_phase "Phase 1: Force Ollama CPU mode" "15-45s" "$SCRIPT_DIR/01_force_ollama_cpu.sh"
run_phase "Phase 2: Validate Ollama health" "1-4 min" "$SCRIPT_DIR/02_check_ollama_health.sh"
run_phase "Phase 3: Install OpenClaw" "1-3 min" "$SCRIPT_DIR/03_install_openclaw.sh"
run_phase "Phase 4: Onboard OpenClaw" "30-90s" "$SCRIPT_DIR/04_onboard_openclaw_gemma4.sh"
run_phase "Phase 5: Harden OpenClaw" "30-90s" "$SCRIPT_DIR/05_harden_openclaw.sh"
run_phase "Phase 5b: Enforce gateway security gate" "20-60s" "$SCRIPT_DIR/05b_gateway_security_check.sh"

if [[ "$SKIP_GATEWAY" -eq 0 && "$AUTO_YES" -eq 0 ]]; then
  printf 'Start the OpenClaw gateway now (localhost only)? [y/N]: '
  read -r answer
  case "$answer" in
    y|Y|yes|YES)
      ;;
    *)
      SKIP_GATEWAY=1
      ;;
  esac
fi

if [[ "$SKIP_GATEWAY" -eq 0 ]]; then
  run_phase "Phase 6: Start OpenClaw gateway" "10-90s" "$SCRIPT_DIR/06_start_gateway.sh" "--yes"
else
  log "Gateway start skipped by option or prompt"
fi

pass "Setup sequence completed"
if [[ "$SKIP_GATEWAY" -eq 0 ]]; then
  printf '[INFO] OpenClaw gateway should now be reachable at http://127.0.0.1:18789/\n'
fi
