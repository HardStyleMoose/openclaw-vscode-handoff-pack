# Release Checklist

## Before tagging

1. Confirm docs match the current behavior.
2. Run bash syntax checks for `scripts/*.sh`.
3. Run PowerShell parse checks for `scripts/*.ps1`.
4. Run no-prompt dry-run guard:
   - `bash scripts/00_run_full_setup.sh --dry-run-prompt --yes --no-model-prompt --restart --skip-detect`
5. Run advanced-option model smoke:
   - `bash scripts/98_smoke_model_picker_advanced.sh`
6. Run readiness verification on a prepared machine if available:
   - `bash scripts/99_verify_setup.sh`
7. Build a release package:
   - `bash scripts/97_package_release.sh --version vX.Y.Z --require-zip --install-zip-if-missing`
8. Review `CHANGELOG.md`.

## Before pushing the tag

1. Ensure `.env` and `.security/` remain untracked.
2. Ensure `dist/` artifacts are not committed.
3. Ensure GitHub Pages content under `site/` renders correctly.
4. Ensure workflows exist and parse:
   - `.github/workflows/validate.yml`
   - `.github/workflows/release.yml`
   - `.github/workflows/pages.yml`

## Tag and publish

1. Push main branch.
2. Create tag:
   - `git tag vX.Y.Z`
3. Push tag:
   - `git push origin vX.Y.Z`
4. Watch the release workflow complete.
5. Verify the GitHub Release includes artifacts and checksums.

## After release

1. Confirm the GitHub Pages site deployed.
2. Check that the setup guide and quick-start links render properly.
3. Confirm the release notes are accurate.
4. Open a follow-up issue for any manual cleanup or roadmap items.
