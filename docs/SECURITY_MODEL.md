# Security Model

## Default posture

- Localhost-only gateway bind
- Mandatory hardening and security gate before gateway startup
- CPU-first local model default to reduce complexity and attack surface for first-time users

## Security controls in flow

1. `scripts/00_preflight_check.sh`
   - WSL/systemd validation
   - sudo priming and baseline checks
2. `scripts/05_harden_openclaw.sh`
   - OpenClaw repair, token generation, audit/fix pass
3. `scripts/05b_gateway_security_check.sh`
   - Security gate before startup
4. `scripts/06_start_gateway.sh`
   - Refuses startup without gate stamp

## Secret hygiene

- `.env` is local-only and ignored by git
- `.env.example` is safe to publish
- Runtime artifacts are stored under `.security/` and ignored by git

## Exposure policy

- Default: local-only (`127.0.0.1` / `loopback`)
- Advanced opt-in only: `--allow-non-localhost` after explicit hardening review
