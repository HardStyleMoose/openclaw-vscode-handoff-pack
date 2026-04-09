# Changelog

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
