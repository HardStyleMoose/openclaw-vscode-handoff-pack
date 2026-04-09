# Supported Platforms

## Primary support target (v1)

- Windows 11 host
- WSL2 with Ubuntu (systemd enabled)
- VS Code with Remote - WSL extension

## Runtime model

- Default runtime: CPU-first (safe beginner path)
- Advanced runtime: GPU-capable hosts can use larger optional models, but GPU acceleration is not auto-enabled by default

## Minimum recommendations

- RAM: 4 GB minimum, 8 GB+ recommended
- Free disk: 12 GB minimum, 20 GB+ recommended
- CPU: x86_64 with modern instruction set (AVX2 preferred)

## Tested setup entry points

- Windows launcher: `./scripts/00_windows_launcher.ps1 -Yes`
- WSL direct: `bash scripts/00_run_full_setup.sh --yes`

## Known constraints

- WSL networking mode `mirrored` can affect localhost reachability from Windows.
- Default gateway bind is localhost-only for security.
- Non-localhost bind is explicit opt-in and not part of the default support path.
