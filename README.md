# OpenClaw VS Code Handoff Pack

![OpenClaw VS Code Handoff Pack banner](site/assets/repo-banner.png)

[![Validate](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/validate.yml/badge.svg)](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/validate.yml)
[![Release](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/release.yml/badge.svg)](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/release.yml)
[![Pages](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/pages.yml/badge.svg)](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/actions/workflows/pages.yml)

Secure, adaptive, Windows-first setup for running OpenClaw with Ollama on Windows 11 + WSL2 Ubuntu.

This repository is designed to be publishable and supportable, not just locally functional. It gives you:

- A guided installer with resumable phases
- Hardware-aware model recommendation before setup
- Beginner-safe CPU-first defaults
- Explicit hardening and gateway security checks
- Local memory embeddings with readiness verification
- Secure Windows localhost tunnel fallback for mirrored WSL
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
- Local memory search is provisioned and verified by the setup flow
- Security gate required before gateway startup
- Windows localhost access can stay on loopback-only gateway mode via the secure tunnel helper when direct bridging is unavailable
- Model recommendation is generated before onboarding
- Resume support prevents rerunning already-completed safe phases
- Readiness report can be generated after setup

## Public Project Surface

- Repository quick start: [README_START_HERE.md](README_START_HERE.md)
- Manual commands: [MANUAL_COMMANDS_REFERENCE.md](MANUAL_COMMANDS_REFERENCE.md)
- Support channels: [SUPPORT.md](SUPPORT.md)
- Troubleshooting: [QUICK_TROUBLESHOOT.md](QUICK_TROUBLESHOOT.md)
- Support matrix: [docs/PLATFORMS.md](docs/PLATFORMS.md)
- Security posture: [docs/SECURITY_MODEL.md](docs/SECURITY_MODEL.md)
- Recovery flow: [docs/RECOVERY_GUIDE.md](docs/RECOVERY_GUIDE.md)
- Release checklist: [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)

## GitHub Pages

This repository includes a GitHub Pages site under `site/` and a deployment workflow at `.github/workflows/pages.yml`.

Once the repo is pushed, the Pages workflow can enable GitHub Pages automatically and publish the site from `main`.

The Pages site includes:

- A polished landing page
- A setup guide
- Support routing and release guidance
- Support, security, and release guidance

## Support Path

Use the right channel for the right kind of input:

- Discussions > Q&A: setup and troubleshooting help
- Discussions > Ideas: early feature exploration
- Issues > Bug report: reproducible defects
- Issues > Feature request: concrete proposals with clear scope

GitHub Discussions:

- [openclaw-vscode-handoff-pack Discussions](https://github.com/HardStyleMoose/openclaw-vscode-handoff-pack/discussions)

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

This workspace is now live on GitHub and GitHub Pages.

## Project Status

This repo is now structured as a public release candidate rather than a one-off handoff folder.
