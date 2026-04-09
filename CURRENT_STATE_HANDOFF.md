# Current State Handoff

## Environment

- Host: Windows 11
- Linux layer: WSL2 Ubuntu
- Editor target: VS Code Remote - WSL (preferred), with a Windows launcher available for PowerShell-first usage

## Confirmed working pieces

- `/etc/wsl.conf` was repaired and should contain:

```ini
[boot]
systemd=true
```

- Node 24 is already installed.
- Ollama is already installed.
- The model `gemma4:e4b` is already pulled.

## New installer flow assets

- `scripts/00_windows_launcher.ps1` for Windows-first execution that calls WSL safely
- `scripts/00_detect_hardware.ps1` for Windows host detection and recommendation handoff
- `scripts/00_detect_hardware.sh` for WSL hardware profile + model recommendation
- `scripts/00_preflight_check.sh` for WSL/systemd/Ollama guardrails
- `scripts/00_run_full_setup.sh` for automated phase orchestration
- `scripts/05b_gateway_security_check.sh` for explicit gateway safety gating
- `scripts/00_windows_connectivity_test.ps1` for Windows localhost bridge checks
- `scripts/97_package_release.sh` for versioned release artifact packaging
- `scripts/98_smoke_model_picker_advanced.sh` for repeatable advanced picker dry-run checks
- `scripts/99_verify_setup.sh` for post-setup readiness verification
- `scripts/99_rollback.sh` for clean reset

## GitHub release automation

- `.github/workflows/validate.yml` now includes dedicated dry-run model picker CI guards.
- `.github/workflows/release.yml` validates, packages, and publishes release artifacts on tag pushes matching `v*`.

## Main blocker before this handoff

Ollama was being started both manually and via systemd during troubleshooting. The intended stable path is:

- use only the `ollama.service` systemd service
- force CPU-only by setting `CUDA_VISIBLE_DEVICES=-1`
- wait until the local API responds on `http://127.0.0.1:11434`
- only then install and onboard OpenClaw

## Goal state

1. Ollama healthy on `http://127.0.0.1:11434`
2. OpenClaw installed from the official installer
3. OpenClaw onboarded to the selected model (auto-recommended by hardware detection unless overridden)
4. OpenClaw hardened and security gate check passed before the gateway is opened
5. Gateway reachable locally at `http://127.0.0.1:18789/`

## Preferred execution paths

- Windows-first launcher: `./scripts/00_windows_launcher.ps1 -Yes`
- Remote-WSL direct: `bash scripts/00_run_full_setup.sh --yes`

## Adaptive model flow

- Detection output: `.security/hardware-spec.json`
- Model selection output: `.security/model-selection.env`
- Override path: set `SETUP_MODEL_OVERRIDE=` in `.env`

## Security defaults

- Gateway should remain localhost-only by default.
- Non-localhost bind is an explicit opt-in and should only be used after reviewing network controls.

## Rule

Do not open the dashboard or gateway until after the OpenClaw hardening phase and the gateway security gate check are complete.
