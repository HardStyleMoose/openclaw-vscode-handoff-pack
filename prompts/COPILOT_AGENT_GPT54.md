# Copilot Agent GPT-5.4 OpenClaw Recovery Prompt

Use this workspace as the source of truth for continuing a Windows 11 + WSL2 Ubuntu setup of Ollama + OpenClaw.

## Goal

1. Make Ollama healthy and reachable on local host port 11434 inside Ubuntu.
2. Force Ollama to CPU/RAM only, not GPU/VRAM.
3. Keep the setup secure before installing and opening OpenClaw gateway.
4. Install and configure OpenClaw to use the local Ollama model gemma4:e4b.
5. Do not open the OpenClaw dashboard until hardening checks pass.

## Preferred automation entry points

- Remote-WSL direct: `bash scripts/00_run_full_setup.sh --yes`
- Windows launcher: `./scripts/00_windows_launcher.ps1 -Yes`

## Known context

- `/etc/wsl.conf` should already include:

```ini
[boot]
systemd=true
```

- Node 24 is already installed.
- Ollama is already installed and gemma4:e4b is already pulled.
- Previous setup scripts were buggy; do not rely on them.
- Use the Ollama systemd service only. Do not run `ollama serve` manually if the service exists.
- The current blocker is Ollama startup being slow or unreliable during GPU discovery. Force CPU-only.

## Instructions

- Show every command before running it.
- Stop on errors and explain the exact failure.
- After each phase, run validation commands and show the outputs.
- Do not proceed to OpenClaw installation until Ollama API calls succeed.
- Do not start or open the OpenClaw gateway dashboard until OpenClaw hardening commands pass.
- Run `scripts/05b_gateway_security_check.sh` before starting gateway.
- Use official install flows over custom scripts.
- Use native Ollama URL and never `/v1`.

## Phases

- Phase 0: Run preflight checks.
- Phase 1: Inspect and fix Ollama service.
- Phase 2: Validate Ollama API and model visibility.
- Phase 3: Install OpenClaw.
- Phase 4: Onboard OpenClaw to local Ollama model gemma4:e4b.
- Phase 5: Harden OpenClaw before gateway use.
- Phase 5b: Enforce gateway security checks.
- Phase 6: Start gateway only after hardening passes.

## Command set

```text
Phase 0:
bash scripts/00_preflight_check.sh

Phase 1:
systemctl cat ollama
sudo systemctl status ollama --no-pager
ss -ltnp | grep 11434 || true
journalctl -u ollama -n 100 --no-pager
sudo systemctl edit ollama.service
Add:
[Service]
Environment="CUDA_VISIBLE_DEVICES=-1"
sudo systemctl daemon-reload
sudo systemctl restart ollama
systemctl cat ollama
sudo systemctl status ollama --no-pager

Phase 2:
curl -s --max-time 60 http://127.0.0.1:11434/api/version
curl -s --max-time 60 http://127.0.0.1:11434/api/tags
ollama list
ollama run gemma4:e4b "hello"
ollama ps

Phase 3:
curl -fsSL https://openclaw.ai/install.sh | bash
openclaw --help
which openclaw

Phase 4:
openclaw onboard --non-interactive --auth-choice ollama --custom-base-url "http://127.0.0.1:11434" --custom-model-id "gemma4:e4b" --accept-risk
openclaw onboard --install-daemon
openclaw models list

Phase 5:
openclaw doctor --repair --yes
openclaw doctor --generate-gateway-token
openclaw security audit
openclaw security audit --deep
openclaw security audit --fix
grep -n '"mode"\|"bind"\|"auth"\|"dmScope"' ~/.openclaw/openclaw.json || true
openclaw models set ollama/gemma4:e4b
openclaw models list

Phase 5b:
bash scripts/05b_gateway_security_check.sh

Phase 6:
openclaw gateway status
openclaw gateway start
```

## Success condition

- Ollama API is healthy.
- OpenClaw hardening and gateway security gate pass.
- Gateway starts.
- Only then tell me to open local host port 18789.
