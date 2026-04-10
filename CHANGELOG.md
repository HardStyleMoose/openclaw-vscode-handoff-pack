# Changelog

## 0.2.6 - TerminalSick OpenClaw rebrand

- Renamed the public project brand to `TerminalSick OpenClaw`.
- Updated GitHub, Pages, Discussions, and security-policy links for the new repository slug.
- Updated packaging so release artifacts now use the `terminalsick-openclaw-<version>` basename.
- Regenerated the repository banner and social preview assets for the new brand.

## 0.2.5 - Local memory search and secure loopback access

- Added automatic local memory-search provisioning for WSL installs:
  - `scripts/03_install_openclaw.sh`
  - `scripts/05_harden_openclaw.sh`
  - `scripts/99_verify_setup.sh`
- Added a secure Windows localhost tunnel fallback for loopback-only gateway access from mirrored WSL:
  - `scripts/00_windows_gateway_tunnel.ps1`
  - `scripts/00_windows_gateway_tunnel_worker.js`
  - `scripts/00_wsl_socket_stdio_bridge.py`
  - `scripts/00_windows_connectivity_test.ps1`
  - `scripts/00_windows_launcher.ps1`
- Updated docs, tasks, and `.env.example` to cover local memory readiness and secure tunnel control.

## 0.2.4 - Support path and branding polish

- Added generated branding assets for repository banner and social preview:
  - `site/assets/repo-banner.png`
  - `site/assets/social-preview.png`
  - `scripts/96_generate_branding_assets.ps1`
- Added GitHub issue forms and issue contact routing:
  - `.github/ISSUE_TEMPLATE/bug_report.yml`
  - `.github/ISSUE_TEMPLATE/feature_request.yml`
  - `.github/ISSUE_TEMPLATE/config.yml`
- Added `SUPPORT.md` and wired support routing into the repository and guide.
- Enabled GitHub Discussions to provide structured categories for Q&A, Ideas, General, and Announcements.
- Updated the Pages site with Open Graph/Twitter metadata and support-path content.

## 0.2.3 - GitHub publish fix

- Fixed the validation workflow secret scan so it does not match its own workflow definition.
- Updated the Pages workflow to auto-enable GitHub Pages on first deployment.

## 0.2.2 - GitHub landing page and Pages site

- Added root repository landing page:
  - `README.md`
- Added GitHub Pages site and guide:
  - `site/index.html`
  - `site/guide/index.html`
  - `site/assets/styles.css`
- Added release checklist and PR template:
  - `docs/RELEASE_CHECKLIST.md`
  - `.github/PULL_REQUEST_TEMPLATE.md`
- Added GitHub Pages deployment workflow:
  - `.github/workflows/pages.yml`
- Extended packaging script to include public repo assets and optional zip enforcement/install behavior.

## 0.2.1 - Release packaging and CI smoke guards

- Added advanced-option model picker smoke test script:
  - `scripts/98_smoke_model_picker_advanced.sh`
- Added release packaging script to create `.zip`, `.tar.gz`, and checksum artifacts:
  - `scripts/97_package_release.sh`
- Added a dedicated model-picker dry-run CI job to:
  - `.github/workflows/validate.yml`
- Added GitHub tag-based release workflow:
  - `.github/workflows/release.yml`
- Added VS Code tasks for advanced dry-run smoke and local release packaging.

## 0.2.0 - Product-ready adaptive flow

- Added hardware detection and model recommendation scripts:
  - `scripts/00_detect_hardware.sh`
  - `scripts/00_detect_hardware.ps1`
  - `scripts/model-recommendations.json`
- Updated setup orchestration with progress counters and resumable state.
- Added one-command setup validation script: `scripts/99_verify_setup.sh`.
- Added product docs:
  - `docs/PLATFORMS.md`
  - `docs/SECURITY_MODEL.md`
  - `docs/RECOVERY_GUIDE.md`
- Added repo governance files:
  - `SECURITY.md`
  - `CONTRIBUTING.md`
  - `LICENSE`
- Added CI validation workflow:
  - `.github/workflows/validate.yml`
