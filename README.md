# OpenClaw VS Code Handoff Pack

Secure, adaptive, Windows-first setup for running OpenClaw with Ollama on Windows 11 + WSL2 Ubuntu.

This repository is designed to be publishable and supportable, not just locally functional. It gives you:

- A guided installer with resumable phases
- Hardware-aware model recommendation before setup
- Beginner-safe CPU-first defaults
- Explicit hardening and gateway security checks
- Windows launcher flow and Remote-WSL flow
- Validation, release packaging, and GitHub Pages publishing

## Who This Is For

- Beginners who want one clear local setup path
- Developers who want override controls, validation, and reproducible releases
- Maintainers who need CI, release assets, and public-facing documentation

## Recommended Path

Windows PowerShell:

```powershell
./scripts/00_windows_launcher.ps1 -Yes
```

Remote-WSL:

```bash
bash scripts/00_run_full_setup.sh --yes
```

## Core Guarantees

- Localhost-only by default
- Security gate required before gateway startup
- Model recommendation is generated before onboarding
- Resume support prevents rerunning already-completed safe phases
- Readiness report can be generated after setup

## Public Project Surface

- Repository quick start: [README_START_HERE.md](README_START_HERE.md)
- Manual commands: [MANUAL_COMMANDS_REFERENCE.md](MANUAL_COMMANDS_REFERENCE.md)
- Troubleshooting: [QUICK_TROUBLESHOOT.md](QUICK_TROUBLESHOOT.md)
- Support matrix: [docs/PLATFORMS.md](docs/PLATFORMS.md)
- Security posture: [docs/SECURITY_MODEL.md](docs/SECURITY_MODEL.md)
- Recovery flow: [docs/RECOVERY_GUIDE.md](docs/RECOVERY_GUIDE.md)
- Release checklist: [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)

## GitHub Pages

This repository includes a GitHub Pages site under `site/` and a deployment workflow at `.github/workflows/pages.yml`.

Once the repo is pushed and GitHub Pages is set to use GitHub Actions, the site publishes automatically from `main`.

The Pages site includes:

- A polished landing page
- A setup guide
- Support, security, and release guidance

## Release Flow

Build a local release bundle:

```bash
bash scripts/97_package_release.sh --version v0.2.1 --require-zip --install-zip-if-missing
```

Run CI-safe model picker smoke checks:

```bash
bash scripts/00_run_full_setup.sh --dry-run-prompt --yes --no-model-prompt --restart --skip-detect
bash scripts/98_smoke_model_picker_advanced.sh
```

Create a GitHub release after push:

```bash
git tag v0.2.1
git push origin v0.2.1
```

## What Still Requires Your GitHub Account

This workspace is ready to publish, but remote GitHub creation cannot be completed from here because GitHub CLI is not authenticated on this machine.

When you are ready:

```bash
gh auth login
gh repo create openclaw-vscode-handoff-pack --public --source=. --remote=origin --push
```

Then enable GitHub Pages to use GitHub Actions in repository settings if it is not already enabled.

## Project Status

This repo is now structured as a public release candidate rather than a one-off handoff folder.
