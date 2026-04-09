#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PROFILE_PATH="${SETUP_HARDWARE_PROFILE:-$REPO_ROOT/.security/hardware-spec.json}"
MODEL_SELECTION_ENV="${SETUP_MODEL_SELECTION_ENV:-$REPO_ROOT/.security/model-selection.env}"
RULES_PATH="${SETUP_MODEL_RULES_FILE:-$SCRIPT_DIR/model-recommendations.json}"
MIN_RAM_MB="${SETUP_MIN_RAM_MB:-4096}"
MIN_DISK_MB="${SETUP_MIN_DISK_MB:-12288}"
WRITE_ENV=0
QUIET=0

log() {
  if [[ "$QUIET" -eq 0 ]]; then
    printf '[INFO] %s\n' "$*"
  fi
}

warn() {
  printf '[WARN] %s\n' "$*"
}

pass() {
  if [[ "$QUIET" -eq 0 ]]; then
    printf '[PASS] %s\n' "$*"
  fi
}

usage() {
  cat <<'USAGE'
Usage: bash scripts/00_detect_hardware.sh [options]

Options:
  --write-env                 Write selected model env file for setup orchestration
  --output-json <path>        Override hardware profile output path
  --output-env <path>         Override model selection env output path
  --quiet                     Reduce console output
  --help                      Show this help
USAGE
}

json_escape() {
  local text="$1"
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/ }"
  text="${text//$'\r'/ }"
  printf '%s' "$text"
}

trim_quotes() {
  local value="$1"
  value="${value#\"}"
  value="${value%\"}"
  value="${value#\'}"
  value="${value%\'}"
  printf '%s' "$value"
}

read_override_from_env_file() {
  local env_file="$REPO_ROOT/.env"
  if [[ ! -f "$env_file" ]]; then
    return 0
  fi

  local raw_override=""
  raw_override="$(sed -nE 's/^[[:space:]]*SETUP_MODEL_OVERRIDE[[:space:]]*=[[:space:]]*(.*)[[:space:]]*$/\1/p' "$env_file" | tail -n 1 | tr -d '\r')"
  raw_override="$(trim_quotes "$raw_override")"
  if [[ -n "$raw_override" ]]; then
    printf '%s' "$raw_override"
  fi
}

while (($# > 0)); do
  case "$1" in
    --write-env)
      WRITE_ENV=1
      ;;
    --output-json)
      shift
      PROFILE_PATH="${1:-}"
      ;;
    --output-env)
      shift
      MODEL_SELECTION_ENV="${1:-}"
      ;;
    --quiet)
      QUIET=1
      ;;
    --help)
      usage
      exit 0
      ;;
    *)
      printf '[FAIL] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
  shift
done

[[ -f "$RULES_PATH" ]] || warn "Recommendation matrix file not found at $RULES_PATH; using built-in defaults"

ram_mb="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)"
cpu_cores="$(nproc 2>/dev/null || echo 1)"
cpu_model="$(lscpu 2>/dev/null | sed -nE 's/^Model name:[[:space:]]*(.*)$/\1/p' | head -n 1)"
if [[ -z "$cpu_model" ]]; then
  cpu_model="$(awk -F: '/model name/ {gsub(/^ /, "", $2); print $2; exit}' /proc/cpuinfo 2>/dev/null || true)"
fi
cpu_arch="$(uname -m)"
os_pretty="$(grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '\"')"
if [[ -z "$os_pretty" ]]; then
  os_pretty="unknown"
fi

disk_mb="$(df -Pm "$HOME" | awk 'NR==2 {print $4}')"
if [[ -z "$disk_mb" ]]; then
  disk_mb=0
fi

avx2_supported=false
if grep -qw avx2 /proc/cpuinfo 2>/dev/null; then
  avx2_supported=true
fi

gpu_vendor="none"
gpu_name="none"
gpu_memory_mb=0
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia_line="$(nvidia-smi --query-gpu=name,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n 1 || true)"
  if [[ -n "$nvidia_line" ]]; then
    gpu_vendor="nvidia"
    gpu_name="$(printf '%s' "$nvidia_line" | cut -d, -f1 | xargs)"
    gpu_memory_mb_raw="$(printf '%s' "$nvidia_line" | cut -d, -f2 | tr -dc '0-9')"
    gpu_memory_mb="${gpu_memory_mb_raw:-0}"
  fi
elif command -v rocm-smi >/dev/null 2>&1; then
  gpu_vendor="amd"
  gpu_name="detected-by-rocm-smi"
elif lspci 2>/dev/null | grep -qiE 'vga|3d'; then
  if lspci 2>/dev/null | grep -qi 'nvidia'; then
    gpu_vendor="nvidia"
  elif lspci 2>/dev/null | grep -qi 'amd\|advanced micro devices'; then
    gpu_vendor="amd"
  elif lspci 2>/dev/null | grep -qi 'intel'; then
    gpu_vendor="intel"
  fi
  gpu_name="detected-by-lspci"
fi

recommendation_tier="balanced"
recommended_model="gemma4:e4b"
advanced_model="qwen2.5:3b"
recommendation_notes="Balanced CPU-first default"
if (( ram_mb < 6144 )); then
  recommendation_tier="low-memory"
  recommended_model="gemma2:2b"
  advanced_model="gemma4:e4b"
  recommendation_notes="Low memory detected; smaller model recommended"
elif (( ram_mb >= 16385 )); then
  recommendation_tier="high-memory"
  recommended_model="gemma4:e4b"
  advanced_model="qwen2.5:7b"
  recommendation_notes="High memory detected; advanced model optional"
fi

if [[ "$gpu_vendor" != "none" ]] && (( ram_mb >= 16385 )); then
  advanced_model="qwen2.5:14b"
fi

model_override="${SETUP_MODEL_OVERRIDE:-}"
if [[ -z "$model_override" ]]; then
  model_override="$(read_override_from_env_file || true)"
fi

selected_model="$recommended_model"
selection_source="auto"
if [[ -n "$model_override" ]]; then
  selected_model="$model_override"
  selection_source="override"
  recommendation_notes="Model override supplied by user"
fi

meets_min_ram=true
if (( ram_mb < MIN_RAM_MB )); then
  meets_min_ram=false
fi

meets_min_disk=true
if (( disk_mb < MIN_DISK_MB )); then
  meets_min_disk=false
fi

timestamp_utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
mkdir -p "$(dirname "$PROFILE_PATH")"
cat >"$PROFILE_PATH" <<EOF
{
  "schemaVersion": "1.0.0",
  "generatedAtUtc": "${timestamp_utc}",
  "host": {
    "os": "$(json_escape "$os_pretty")",
    "architecture": "$(json_escape "$cpu_arch")",
    "cpuModel": "$(json_escape "$cpu_model")",
    "cpuCores": ${cpu_cores},
    "ramMb": ${ram_mb},
    "diskFreeMb": ${disk_mb},
    "avx2Supported": ${avx2_supported},
    "gpuVendor": "$(json_escape "$gpu_vendor")",
    "gpuName": "$(json_escape "$gpu_name")",
    "gpuMemoryMb": ${gpu_memory_mb}
  },
  "minimumRequirements": {
    "ramMb": ${MIN_RAM_MB},
    "diskMb": ${MIN_DISK_MB},
    "meetsRam": ${meets_min_ram},
    "meetsDisk": ${meets_min_disk}
  },
  "recommendation": {
    "tier": "$(json_escape "$recommendation_tier")",
    "selectedModel": "$(json_escape "$selected_model")",
    "recommendedModel": "$(json_escape "$recommended_model")",
    "advancedModel": "$(json_escape "$advanced_model")",
    "source": "$(json_escape "$selection_source")",
    "notes": "$(json_escape "$recommendation_notes")"
  }
}
EOF

if [[ "$WRITE_ENV" -eq 1 ]]; then
  mkdir -p "$(dirname "$MODEL_SELECTION_ENV")"
  cat >"$MODEL_SELECTION_ENV" <<EOF
SETUP_MODEL_ID='${selected_model}'
SETUP_MODEL_SOURCE='${selection_source}'
SETUP_RECOMMENDED_MODEL_ID='${recommended_model}'
SETUP_ADVANCED_MODEL_ID='${advanced_model}'
SETUP_RECOMMENDATION_TIER='${recommendation_tier}'
SETUP_DETECTED_RAM_MB='${ram_mb}'
SETUP_DETECTED_DISK_MB='${disk_mb}'
SETUP_DETECTED_CPU_CORES='${cpu_cores}'
SETUP_DETECTED_GPU_VENDOR='${gpu_vendor}'
SETUP_DETECTED_GPU_MEMORY_MB='${gpu_memory_mb}'
SETUP_MIN_RAM_MB='${MIN_RAM_MB}'
SETUP_MIN_DISK_MB='${MIN_DISK_MB}'
SETUP_MEETS_MIN_RAM='${meets_min_ram}'
SETUP_MEETS_MIN_DISK='${meets_min_disk}'
EOF
fi

rm -f "$REPO_ROOT/.security/hardware-profile.json"

log "Hardware profile saved: $PROFILE_PATH"
if [[ "$WRITE_ENV" -eq 1 ]]; then
  log "Model selection env saved: $MODEL_SELECTION_ENV"
fi
log "Detected RAM: ${ram_mb} MB, disk free: ${disk_mb} MB, CPU cores: ${cpu_cores}, GPU: ${gpu_vendor}"
log "Selected model: ${selected_model} (source: ${selection_source}, tier: ${recommendation_tier})"
if [[ "$meets_min_ram" != "true" ]]; then
  warn "Detected RAM (${ram_mb} MB) is below minimum requirement (${MIN_RAM_MB} MB)"
fi
if [[ "$meets_min_disk" != "true" ]]; then
  warn "Disk free (${disk_mb} MB) is below minimum recommendation (${MIN_DISK_MB} MB)"
fi
pass "Hardware detection complete"
