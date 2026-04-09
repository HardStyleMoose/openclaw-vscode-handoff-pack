# OpenClaw + Ollama VS Code Handoff Pack

This workspace contains a secure, guided installer flow for OpenClaw + Ollama on Windows 11 with WSL2 Ubuntu.

The installer is now adaptive:

- Detects hardware specs before setup
- Recommends a model per machine
- Keeps CPU-first defaults for beginner safety
- Supports advanced model override when needed

Default security posture:

- Run setup from WSL commands only.
- Keep gateway bind localhost-only.
- Keep Windows access on `http://127.0.0.1:18789/` by using the Windows secure tunnel helper when mirrored WSL blocks direct localhost access.
- Require hardening plus security gate checks before gateway start.
- Treat LAN exposure as explicit opt-in after review.

## Fast start (Windows-first launcher)

Use this when your active terminal is PowerShell.

1. Open PowerShell in this repository root.
2. Run: `./scripts/00_windows_launcher.ps1 -Yes`
3. The launcher runs hardware detection and writes a recommendation before setup phases begin.
4. Wait for phase checks to pass and connectivity tests to complete.
5. Open `http://127.0.0.1:18789/` only after the script reports success.

If prompted with `[sudo] password for <user>:` during WSL commands, enter your Ubuntu/WSL password and press Enter.

If Windows localhost bridge checks fail but WSL checks pass, the launcher will try to start a secure Windows localhost tunnel automatically before falling back to VS Code Remote - WSL guidance.
To enforce strict Windows-side reachability, run:

- `./scripts/00_windows_launcher.ps1 -Yes -StrictWindowsBridge`

If you want confirmation prompts before gateway start, run without `-Yes`.

## Fast start (Remote-WSL direct)

Use this when VS Code is already in Remote - WSL.

1. Open the folder in VS Code.
2. Reopen in Remote - WSL.
3. Run: `bash scripts/00_run_full_setup.sh --yes`

For an interactive prompt before gateway start:

- `bash scripts/00_run_full_setup.sh`

Guided mode also includes an interactive model picker (recommended/advanced/custom) after hardware detection.
To keep guided mode but skip model prompt:

- `bash scripts/00_run_full_setup.sh --no-model-prompt`

When resuming from later phases (index > 4), model picking is intentionally skipped to prevent mid-run model drift.
Use a full restart if you want to reselect a model:

- `bash scripts/00_run_full_setup.sh --restart`

## Secure phase order

- Phase D: `scripts/00_detect_hardware.sh --write-env`
- Phase 0: `scripts/00_preflight_check.sh`
- Phase 1: `scripts/01_force_ollama_cpu.sh`
- Phase 2: `scripts/02_check_ollama_health.sh`
- Phase 3: `scripts/03_install_openclaw.sh`
- Phase 4: `scripts/04_onboard_openclaw_gemma4.sh`
- Phase 5: `scripts/05_harden_openclaw.sh`
- Phase 5b: `scripts/05b_gateway_security_check.sh`
- Phase 6: `scripts/06_start_gateway.sh`

Do not skip step 5b. Step 6 enforces it.

## Resume and restart behavior

`scripts/00_run_full_setup.sh` writes progress state to `.security/setup-state/`.

- Resume from previous progress: `bash scripts/00_run_full_setup.sh --yes`
- Force clean restart: `bash scripts/00_run_full_setup.sh --restart --yes`
- Resume from a specific phase index: `bash scripts/00_run_full_setup.sh --resume-from 4 --yes`

Model picker dry run (no preflight/hardening/gateway phases):

- `bash scripts/00_run_full_setup.sh --dry-run-prompt --restart`

Advanced-option dry run smoke test:

- `bash scripts/98_smoke_model_picker_advanced.sh`

## Verify setup readiness

Run after setup to generate a readiness report:

- `bash scripts/99_verify_setup.sh`

Report output (default): `.security/setup-validation-report.json`

The readiness report now includes local memory embedding readiness.

To inspect memory search directly:

- `openclaw memory status --deep`

## LAN exposure policy

The default flow blocks non-localhost bind values. If you intentionally choose LAN exposure, review hardening first, then run:

- `bash scripts/06_start_gateway.sh --allow-non-localhost --yes`

Do this only after validating your network controls.

## Secure Windows tunnel for mirrored WSL

When WSL is in mirrored networking mode, Windows can fail to reach a loopback-only gateway directly. Use the secure tunnel helper instead of switching the gateway to `lan`:

- Start: `./scripts/00_windows_gateway_tunnel.ps1 -Action Start`
- Status: `./scripts/00_windows_gateway_tunnel.ps1 -Action Status`
- Stop: `./scripts/00_windows_gateway_tunnel.ps1 -Action Stop`

The tunnel keeps the OpenClaw gateway bound to WSL loopback and republishes it on Windows localhost only.

## Recovery and support

- Troubleshooting guide: `QUICK_TROUBLESHOOT.md`
- Full rollback: `bash scripts/99_rollback.sh`
- Public repo landing page: `README.md`
- GitHub Pages site source: `site/`
- Release checklist: `docs/RELEASE_CHECKLIST.md`

## GitHub release packaging

Create release artifacts locally (zip, tar.gz, checksums):

- `bash scripts/97_package_release.sh --version v0.2.1 --require-zip --install-zip-if-missing`

Artifacts are written to `dist/`.

Release automation:

- `.github/workflows/validate.yml` runs dry-run model picker guards on push/PR.
- `.github/workflows/release.yml` packages and publishes artifacts when you push a tag like `v0.2.1`.
- `.github/workflows/pages.yml` deploys the GitHub Pages site from `site/`.

Typical release steps:

1. Update docs/changelog.
2. Commit and push to `main`.
3. Create and push a tag: `git tag v0.2.1 && git push origin v0.2.1`.
4. Wait for the release workflow to publish the GitHub release with attached assets.

## Local .env setup and hardening

Use this to create or secure `.env` for local Windows helper scripts:

- `./scripts/00_secure_env.ps1`

What it does:

- Creates `.env` from `.env.example` if missing.
- Tightens ACL permissions on `.env`.
- Marks `.env` as hidden on Windows.
- Applies WSL file mode tightening (`chmod 600`) when available.

Optional adaptive settings in `.env`:

- `SETUP_MODEL_OVERRIDE=` to force a specific model
- `SETUP_MIN_RAM_MB=` and `SETUP_MIN_DISK_MB=` to tune minimum checks
- `ENFORCE_MIN_SPECS=1` to fail preflight on undersized machines

## Desktop shortcuts with your .ico icons

Create shortcuts on your Desktop (folder: `OpenClaw Shortcuts`) using icons from `Allin1-setup-etc-icons/`:

- `./scripts/00_create_windows_shortcuts.ps1`

Created shortcuts:

- OpenClaw Setup Auto
- OpenClaw Dashboard
- OpenClaw Control Panel Check

The control panel shortcut runs connectivity validation and writes the Windows bridge health stamp to `.security/windows-bridge-health.json` when checks pass.

## Key files

- `CURRENT_STATE_HANDOFF.md`
- `MANUAL_COMMANDS_REFERENCE.md`
- `prompts/CODEX_53_OR_54.md`
- `.vscode/tasks.json`
- `scripts/00_detect_hardware.sh`
- `scripts/00_detect_hardware.ps1`
- `scripts/model-recommendations.json`
- `scripts/97_package_release.sh`
- `scripts/98_smoke_model_picker_advanced.sh`
- `scripts/99_verify_setup.sh`
- `docs/PLATFORMS.md`
- `docs/SECURITY_MODEL.md`
- `docs/RECOVERY_GUIDE.md`
