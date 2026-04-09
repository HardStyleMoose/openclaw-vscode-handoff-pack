param(
  [string]$RepoPath,
  [switch]$SkipHide
)

$ErrorActionPreference = "Stop"

function Resolve-RepoPath {
  param([string]$InputPath)

  if ([string]::IsNullOrWhiteSpace($InputPath)) {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
  }

  return (Resolve-Path $InputPath).Path
}

function Convert-ToWslPath {
  param([string]$WindowsPath)

  $trimmed = $WindowsPath -replace '\\$',''
  if ($trimmed -match '^(?<drive>[A-Za-z]):\\(?<rest>.*)$') {
    $drive = $Matches.drive.ToLower()
    $rest = $Matches.rest -replace '\\','/'
    return "/mnt/$drive/$rest"
  }

  throw "Unsupported path format for WSL conversion: $WindowsPath"
}

function Protect-LocalFile {
  param([Parameter(Mandatory=$true)][string]$Path)

  try {
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    icacls $Path /inheritance:r /grant:r "${identity}:(R,W)" "SYSTEM:(F)" "Administrators:(F)" /c | Out-Null
  } catch {
    Write-Host "[WARN] Could not harden ACL for ${Path}: $($_.Exception.Message)"
  }
}

$repoRoot = Resolve-RepoPath -InputPath $RepoPath
$envPath = Join-Path $repoRoot ".env"
$examplePath = Join-Path $repoRoot ".env.example"

if (-not (Test-Path $envPath)) {
  if (Test-Path $examplePath) {
    Copy-Item -Path $examplePath -Destination $envPath -Force
    Write-Host "[INFO] Created .env from .env.example"
  } else {
    @"
OLLAMA_URL=http://127.0.0.1:11434/api/version
OPENCLAW_GATEWAY_URL=http://127.0.0.1:18789/
CONNECTIVITY_TIMEOUT_SECONDS=10
OPENCLAW_GATEWAY_PORT=18789
OPENCLAW_GATEWAY_START_TIMEOUT=90
ENFORCE_MIN_SPECS=0
AUTO_PULL_MODEL=1
SETUP_MODEL_OVERRIDE=
SETUP_MIN_RAM_MB=4096
SETUP_MIN_DISK_MB=12288
OPENCLAW_WINDOWS_BRIDGE_STAMP=.security/windows-bridge-health.json
SETUP_VALIDATION_REPORT=.security/setup-validation-report.json
OPENCLAW_GATEWAY_TOKEN=
OPENCLAW_CONTROL_UI_TOKEN=
"@ | Set-Content -Path $envPath -Encoding UTF8
    Write-Host "[INFO] Created .env with secure defaults"
  }
}

Protect-LocalFile -Path $envPath

if (-not $SkipHide) {
  try {
    $item = Get-Item -Path $envPath -Force
    if (-not ($item.Attributes -band [IO.FileAttributes]::Hidden)) {
      $item.Attributes = $item.Attributes -bor [IO.FileAttributes]::Hidden
    }
  } catch {
    Write-Host "[WARN] Could not hide .env: $($_.Exception.Message)"
  }
}

try {
  $envWslPath = Convert-ToWslPath -WindowsPath $envPath
  wsl bash -lc "chmod 600 '$envWslPath' >/dev/null 2>&1 || true" | Out-Null
} catch {
  Write-Host "[WARN] Could not apply WSL chmod to .env: $($_.Exception.Message)"
}

Write-Host "[PASS] .env secured at: $envPath"
