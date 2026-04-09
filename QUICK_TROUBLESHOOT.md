# Quick Troubleshoot

## 1) Setup fails immediately

- Ensure VS Code is opened in Remote - WSL, not a Windows PowerShell-only workspace.
- Run: `bash scripts/00_detect_hardware.sh --write-env`
- Run: `bash scripts/00_preflight_check.sh`
- If preflight says sudo is not ready, run `sudo -v` once and retry.

If setup was interrupted, resume with:

- `bash scripts/00_run_full_setup.sh --yes`

## 2) Ollama API is unreachable

- Run: `sudo systemctl status ollama --no-pager`
- Run: `journalctl -u ollama -n 100 --no-pager`
- Run: `curl -s --max-time 60 http://127.0.0.1:11434/api/version`
- If the model is missing, run: `ollama pull gemma4:e4b`

## 3) OpenClaw hardening fails

- Run: `bash scripts/05_harden_openclaw.sh`
- Run: `bash scripts/05b_gateway_security_check.sh`
- Keep bind local-only (`127.0.0.1`) for default secure flow.

## 4) Windows cannot reach WSL services

- Run from PowerShell: `./scripts/00_windows_connectivity_test.ps1`
- If Ollama is reachable but gateway is not, start gateway after hardening: `bash scripts/06_start_gateway.sh --yes`
- If Windows bridge checks fail but WSL checks pass, use VS Code Remote - WSL.
- If you require strict Windows localhost reachability, run: `./scripts/00_windows_launcher.ps1 -Yes -StrictWindowsBridge`

## 5) Need a clean reset

- Run: `bash scripts/99_rollback.sh`
- Then run: `bash scripts/00_run_full_setup.sh`

If you want to restart from scratch while keeping scripts/tooling installed:

- `bash scripts/00_run_full_setup.sh --restart --yes`

## 6) Verify readiness report

- Run: `bash scripts/99_verify_setup.sh`
- Check report: `.security/setup-validation-report.json`

## 7) Recommended run paths

- Linux-only flow in Remote - WSL: `bash scripts/00_run_full_setup.sh`
- Windows launcher flow: `./scripts/00_windows_launcher.ps1 -Yes`
