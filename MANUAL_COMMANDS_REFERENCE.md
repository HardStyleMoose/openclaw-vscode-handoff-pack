# Manual Commands Reference

## Preferred automatic entry points

```bash
bash scripts/00_run_full_setup.sh --yes
```

From Windows PowerShell:

```powershell
./scripts/00_windows_launcher.ps1 -Yes
```

Strict Windows bridge requirement:

```powershell
./scripts/00_windows_launcher.ps1 -Yes -StrictWindowsBridge
```

If prompted with `[sudo] password for <user>:`, enter your Ubuntu/WSL password and press Enter.

## Detect hardware and model recommendation

WSL direct:

```bash
bash scripts/00_detect_hardware.sh --write-env
```

Windows launcher helper:

```powershell
./scripts/00_detect_hardware.ps1 -WriteEnv
```

This writes:

- `.security/hardware-spec.json`
- `.security/model-selection.env`

## Preflight (run before phase scripts)

```bash
bash scripts/00_preflight_check.sh
```

## Force Ollama to CPU only

```bash
bash scripts/01_force_ollama_cpu.sh
```

## Validate Ollama API

```bash
bash scripts/02_check_ollama_health.sh
```

## Install OpenClaw

```bash
bash scripts/03_install_openclaw.sh
```

## Onboard OpenClaw to local Ollama model

```bash
bash scripts/04_onboard_openclaw_gemma4.sh
```

## Harden OpenClaw before opening gateway

```bash
bash scripts/05_harden_openclaw.sh
bash scripts/05b_gateway_security_check.sh
```

Phase 5 now also enables local memory embeddings when `OPENCLAW_ENABLE_LOCAL_MEMORY_SEARCH=1` and initializes `~/.openclaw/workspace/memory/`.

## Start gateway only after hardening

```bash
bash scripts/06_start_gateway.sh --yes
```

## Optional LAN exposure (explicit opt-in)

```bash
bash scripts/06_start_gateway.sh --allow-non-localhost --yes
```

## Windows connectivity checks

```powershell
./scripts/00_windows_connectivity_test.ps1
```

Required gateway check with bridge stamp write:

```powershell
./scripts/00_windows_connectivity_test.ps1 -RequireGateway -WriteBridgeStamp
```

Required gateway check with secure tunnel fallback for mirrored WSL:

```powershell
./scripts/00_windows_connectivity_test.ps1 -RequireGateway -StartTunnelIfNeeded -WriteBridgeStamp
```

Manual secure tunnel control:

```powershell
./scripts/00_windows_gateway_tunnel.ps1 -Action Start
./scripts/00_windows_gateway_tunnel.ps1 -Action Status
./scripts/00_windows_gateway_tunnel.ps1 -Action Stop
```

## Create or secure .env

```powershell
./scripts/00_secure_env.ps1
```

## Create Desktop shortcuts with custom icons

```powershell
./scripts/00_create_windows_shortcuts.ps1
```

## Rollback and reset

```bash
bash scripts/99_rollback.sh
```

## Resume, restart, and verify

Resume from saved progress:

```bash
bash scripts/00_run_full_setup.sh --yes
```

Force full restart:

```bash
bash scripts/00_run_full_setup.sh --restart --yes
```

Resume from a specific phase index:

```bash
bash scripts/00_run_full_setup.sh --resume-from 4 --yes
```

Guided mode without interactive model picker:

```bash
bash scripts/00_run_full_setup.sh --no-model-prompt
```

Note: if setup resumes from phase index greater than 4, model picker is skipped by design to avoid mid-run model changes. Use restart to reselect:

```bash
bash scripts/00_run_full_setup.sh --restart
```

Model picker dry run (stops after model selection):

```bash
bash scripts/00_run_full_setup.sh --dry-run-prompt --restart
```

Advanced-option dry run smoke test:

```bash
bash scripts/98_smoke_model_picker_advanced.sh
```

Readiness verification report:

```bash
bash scripts/99_verify_setup.sh
```

Direct memory search readiness:

```bash
openclaw memory status --deep
```

## Package and publish a GitHub release

Build release artifacts locally:

```bash
bash scripts/97_package_release.sh --version v0.2.1 --require-zip --install-zip-if-missing
```

The script writes:

- `dist/openclaw-vscode-handoff-pack-<version>.zip`
- `dist/openclaw-vscode-handoff-pack-<version>.tar.gz`
- `dist/openclaw-vscode-handoff-pack-<version>-checksums.txt`

Publish via GitHub Actions:

```bash
git tag v0.2.1
git push origin v0.2.1
```

Tag push triggers `.github/workflows/release.yml`, which validates, packages, and creates a GitHub Release with attached assets.

GitHub Pages deployment runs from `.github/workflows/pages.yml` and publishes the `site/` directory.
