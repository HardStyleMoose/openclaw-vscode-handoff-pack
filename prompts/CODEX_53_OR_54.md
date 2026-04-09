# Codex 5.3 or 5.4 OpenClaw Recovery Prompt

You are a local coding agent operating inside a VS Code / WSL Ubuntu workspace.

## Objective

Recover and finish a secure local OpenClaw + Ollama setup.

## Facts

- Windows 11 host, WSL2 Ubuntu guest.
- Ollama installed in Ubuntu.
- Model gemma4:e4b already pulled.
- Node 24 already installed.
- OpenClaw not fully installed/configured yet.
- Prior custom setup scripts were unreliable; ignore them.
- The intended path is CPU-only Ollama, then OpenClaw onboarding, then OpenClaw hardening, then gateway start.

## Requirements

- Run preflight checks before phase commands.
- Use the Ollama systemd service only.
- Force CPU-only by setting CUDA_VISIBLE_DEVICES=-1 through a systemd override.
- Validate the Ollama API before touching OpenClaw.
- Use the official OpenClaw installer.
- Use onboarding with custom local Ollama base URL and custom model id gemma4:e4b.
- Run OpenClaw doctor and security audit commands before starting the gateway.
- Run dedicated gateway security gate checks before starting gateway.
- Do not open the dashboard until all hardening checks pass.

## Required command sequence

```text
0. Run preflight:
   bash scripts/00_preflight_check.sh
1. Inspect Ollama service and logs.
2. Add systemd override:
   [Service]
   Environment="CUDA_VISIBLE_DEVICES=-1"
3. daemon-reload and restart Ollama.
4. Validate:
   curl -s --max-time 60 http://127.0.0.1:11434/api/version
   curl -s --max-time 60 http://127.0.0.1:11434/api/tags
   ollama list
5. Install OpenClaw:
   curl -fsSL https://openclaw.ai/install.sh | bash
6. Onboard:
   openclaw onboard --non-interactive --auth-choice ollama --custom-base-url "http://127.0.0.1:11434" --custom-model-id "gemma4:e4b" --accept-risk
   openclaw onboard --install-daemon
7. Harden:
   openclaw doctor --repair --yes
   openclaw doctor --generate-gateway-token
   openclaw security audit
   openclaw security audit --deep
   openclaw security audit --fix
   openclaw models set ollama/gemma4:e4b
8. Run security gate checks:
   bash scripts/05b_gateway_security_check.sh
9. Start gateway:
   openclaw gateway status
   openclaw gateway start
```

## Automated entry points

- Remote-WSL direct: bash scripts/00_run_full_setup.sh --yes
- Windows launcher: ./scripts/00_windows_launcher.ps1 -Yes

## Output format

- Show commands before execution.
- Stop on first failure.
- Print concise pass/fail after each phase.
