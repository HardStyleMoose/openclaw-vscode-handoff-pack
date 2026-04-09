# Pull Request

## Summary

Describe the user-visible change and why it is needed.

## Validation

- [ ] Bash syntax checks passed
- [ ] PowerShell parse checks passed
- [ ] `bash scripts/00_run_full_setup.sh --dry-run-prompt --yes --no-model-prompt --restart --skip-detect`
- [ ] `bash scripts/98_smoke_model_picker_advanced.sh`
- [ ] `bash scripts/99_verify_setup.sh` run when applicable

## Security and Docs

- [ ] Secure defaults preserved
- [ ] `.env` and local artifacts remain untracked
- [ ] Docs updated for user-facing changes
- [ ] Release checklist impact reviewed

## Notes

Call out anything reviewers should test manually.
