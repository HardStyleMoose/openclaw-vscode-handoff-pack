# Recovery Guide

## Resume after interruption

- Re-run `bash scripts/00_run_full_setup.sh --yes`
- The orchestrator uses state in `.security/setup-state/` and resumes from the next phase.
- To force a clean rerun: `bash scripts/00_run_full_setup.sh --restart --yes`

## Recover from a failed phase

1. Read the failure output and fix prerequisites.
2. Re-run the specific phase script directly.
3. Re-run full setup to continue orchestration.

## Common recovery commands

- Re-run detection: `bash scripts/00_detect_hardware.sh --write-env`
- Verify readiness: `bash scripts/99_verify_setup.sh`
- Re-secure env (Windows): `./scripts/00_secure_env.ps1`
- Full rollback: `bash scripts/99_rollback.sh`

## Bridge and networking recovery

- Run Windows bridge checks: `./scripts/00_windows_connectivity_test.ps1 -RequireGateway -WriteBridgeStamp`
- If Windows bridge fails but WSL is healthy, use VS Code Remote - WSL.
