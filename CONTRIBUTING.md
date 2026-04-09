# Contributing

## Development principles

- Keep the default path beginner-safe and localhost-first.
- Treat GPU/runtime expansion as advanced opt-in.
- Never commit local secrets or machine-specific artifacts.

## Before opening a PR

1. Run shell syntax checks for bash scripts.
2. Parse PowerShell scripts for syntax errors.
3. Run `bash scripts/00_run_full_setup.sh --dry-run-prompt --yes --no-model-prompt --restart --skip-detect`.
4. Run `bash scripts/98_smoke_model_picker_advanced.sh`.
5. Run `bash scripts/99_verify_setup.sh` in WSL if setup is available.
6. Ensure docs match behavior.
7. Review `docs/RELEASE_CHECKLIST.md` if the change affects packaging, workflows, or public documentation.

## Style and scope

- Prefer small, focused PRs.
- Preserve secure defaults.
- Include docs updates for any user-facing behavior change.
