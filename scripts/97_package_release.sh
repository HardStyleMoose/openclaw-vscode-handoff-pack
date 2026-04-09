#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

OUT_DIR="${RELEASE_OUT_DIR:-$REPO_ROOT/dist}"
VERSION=""
CLEAN_OUTPUT=1
REQUIRE_ZIP=0
INSTALL_ZIP_IF_MISSING=0

usage() {
  cat <<'USAGE'
Usage: bash scripts/97_package_release.sh [options]

Options:
  --version <value>     Version label for package name (default: git tag or UTC timestamp)
  --out-dir <path>      Output directory for artifacts (default: dist/)
  --no-clean            Keep existing package output
  --require-zip         Fail if zip cannot be produced
  --install-zip-if-missing  Try to install zip with apt when unavailable
  --help                Show this help
USAGE
}

log() {
  printf '[INFO] %s\n' "$*"
}

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

while (($# > 0)); do
  case "$1" in
    --version)
      shift
      [[ -n "${1:-}" ]] || fail "--version requires a value"
      VERSION="$1"
      ;;
    --out-dir)
      shift
      [[ -n "${1:-}" ]] || fail "--out-dir requires a value"
      OUT_DIR="$1"
      ;;
    --no-clean)
      CLEAN_OUTPUT=0
      ;;
    --require-zip)
      REQUIRE_ZIP=1
      ;;
    --install-zip-if-missing)
      INSTALL_ZIP_IF_MISSING=1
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

if [[ -z "$VERSION" ]]; then
  if git -C "$REPO_ROOT" describe --tags --exact-match >/dev/null 2>&1; then
    VERSION="$(git -C "$REPO_ROOT" describe --tags --exact-match)"
  else
    VERSION="dev-$(date -u +%Y%m%d%H%M%S)"
  fi
fi

VERSION_SAFE="$(printf '%s' "$VERSION" | tr '/\\: ' '----')"
PKG_BASENAME="openclaw-vscode-handoff-pack-${VERSION_SAFE}"
STAGE_DIR="$OUT_DIR/$PKG_BASENAME"
TAR_FILE="$OUT_DIR/${PKG_BASENAME}.tar.gz"
ZIP_FILE="$OUT_DIR/${PKG_BASENAME}.zip"
CHECKSUM_FILE="$OUT_DIR/${PKG_BASENAME}-checksums.txt"

mkdir -p "$OUT_DIR"

if [[ "$CLEAN_OUTPUT" -eq 1 ]]; then
  rm -rf "$STAGE_DIR" "$TAR_FILE" "$ZIP_FILE" "$CHECKSUM_FILE"
fi

mkdir -p "$STAGE_DIR"

declare -a include_paths=(
  "README.md"
  "README_START_HERE.md"
  "MANUAL_COMMANDS_REFERENCE.md"
  "CURRENT_STATE_HANDOFF.md"
  "QUICK_TROUBLESHOOT.md"
  "SUPPORT.md"
  "CHANGELOG.md"
  "CONTRIBUTING.md"
  "SECURITY.md"
  "LICENSE"
  ".env.example"
  ".gitignore"
  ".github"
  "docs"
  "prompts"
  "scripts"
  "site"
  "Allin1-setup-etc-icons"
)

for path in "${include_paths[@]}"; do
  [[ -e "$REPO_ROOT/$path" ]] || fail "Required path not found: $path"
  cp -a "$REPO_ROOT/$path" "$STAGE_DIR/"
done

if [[ -f "$REPO_ROOT/.vscode/tasks.json" ]]; then
  mkdir -p "$STAGE_DIR/.vscode"
  cp -a "$REPO_ROOT/.vscode/tasks.json" "$STAGE_DIR/.vscode/tasks.json"
fi

SOURCE_COMMIT="$(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo "unknown")"
cat >"$STAGE_DIR/RELEASE_MANIFEST.txt" <<EOF
Package: $PKG_BASENAME
Version: $VERSION
Generated UTC: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
Source commit: $SOURCE_COMMIT

Contents:
- scripts/
- docs/
- prompts/
- Allin1-setup-etc-icons/
- .vscode/tasks.json
- README_START_HERE.md
- MANUAL_COMMANDS_REFERENCE.md
- CURRENT_STATE_HANDOFF.md
- QUICK_TROUBLESHOOT.md
- SUPPORT.md
- CHANGELOG.md
- CONTRIBUTING.md
- SECURITY.md
- LICENSE
- .env.example
- .gitignore
EOF

log "Creating tar.gz package"
tar -C "$OUT_DIR" -czf "$TAR_FILE" "$PKG_BASENAME"

if ! command -v zip >/dev/null 2>&1 && [[ "$INSTALL_ZIP_IF_MISSING" -eq 1 ]]; then
  if command -v sudo >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1; then
    log "Installing zip because --install-zip-if-missing was requested"
    sudo apt-get update
    sudo apt-get install -y zip
  else
    log "zip install requested, but apt-get or sudo is unavailable"
  fi
fi

if command -v zip >/dev/null 2>&1; then
  log "Creating zip package"
  (
    cd "$OUT_DIR"
    zip -rq "$(basename "$ZIP_FILE")" "$PKG_BASENAME"
  )
else
  if [[ "$REQUIRE_ZIP" -eq 1 ]]; then
    fail "zip command not found and --require-zip was specified"
  fi
  log "zip command not found; skipping zip package"
fi

log "Writing checksum file"
(
  cd "$OUT_DIR"
  : >"$(basename "$CHECKSUM_FILE")"
  if [[ -f "$TAR_FILE" ]]; then
    sha256sum "$(basename "$TAR_FILE")" >>"$(basename "$CHECKSUM_FILE")"
  fi
  if [[ -f "$ZIP_FILE" ]]; then
    sha256sum "$(basename "$ZIP_FILE")" >>"$(basename "$CHECKSUM_FILE")"
  fi
)

log "Release package complete"
log "Staging directory: $STAGE_DIR"
if [[ -f "$TAR_FILE" ]]; then
  log "Artifact: $TAR_FILE"
fi
if [[ -f "$ZIP_FILE" ]]; then
  log "Artifact: $ZIP_FILE"
fi
log "Checksums: $CHECKSUM_FILE"