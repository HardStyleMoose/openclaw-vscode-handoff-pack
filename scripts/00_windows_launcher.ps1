param(
  [string]$RepoPath,
  [switch]$Yes,
  [switch]$SkipGateway,
  [switch]$SkipDetect,
  [switch]$TestConnectivityOnly,
  [switch]$StrictWindowsBridge,
  [switch]$SkipSecureTunnel
)

$ErrorActionPreference = "Stop"

function Resolve-RepoPath {
  param([string]$InputPath)

  if ([string]::IsNullOrWhiteSpace($InputPath)) {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
  }

  return (Resolve-Path $InputPath).Path
}

function Test-Wsl {
  $null = Get-Command wsl -ErrorAction Stop
  $distros = wsl -l -q
  if (-not $distros) {
    throw "No WSL distributions found. Install Ubuntu in WSL before running setup."
  }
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

function Invoke-WslCommand {
  param([string]$Command)

  Write-Host "+ wsl bash -lc `"$Command`""
  wsl bash -lc $Command
  if ($LASTEXITCODE -ne 0) {
    throw "WSL command failed: $Command"
  }
}

function Get-WslNetworkingMode {
  try {
    $wslConfigPath = Join-Path $HOME ".wslconfig"
    if (-not (Test-Path $wslConfigPath)) {
      return $null
    }

    foreach ($line in (Get-Content $wslConfigPath -ErrorAction Stop)) {
      if ($line -match '^\s*networkingMode\s*=\s*(.+?)\s*$') {
        return $Matches[1].Trim().ToLowerInvariant()
      }
    }
  } catch {
    return $null
  }

  return $null
}

function Test-WslSideHealth {
  param(
    [string]$RepoWslPath,
    [switch]$RequireGateway
  )

  $gatewayCheck = ""
  if ($RequireGateway) {
    $gatewayCheck = "&& curl -fsS --max-time 8 http://127.0.0.1:18789/ >/dev/null 2>&1"
  }

  $cmd = "cd '$RepoWslPath' && export PATH=`"`$HOME/.npm-global/bin:`$PATH`" && curl -fsS --max-time 8 http://127.0.0.1:11434/api/version >/dev/null 2>&1 $gatewayCheck"
  wsl bash -lc $cmd
  return ($LASTEXITCODE -eq 0)
}

try {
  Test-Wsl
  $repoWindowsPath = Resolve-RepoPath -InputPath $RepoPath
  $repoWslPath = Convert-ToWslPath -WindowsPath $repoWindowsPath

  Write-Host "[INFO] Repository (Windows): $repoWindowsPath"
  Write-Host "[INFO] Repository (WSL): $repoWslPath"

  if ($TestConnectivityOnly) {
    Write-Host "[INFO] Running Windows connectivity checks only"
    $connectivityArgs = @{
      RepoPath = $repoWindowsPath
    }
    if (-not $SkipSecureTunnel) {
      $connectivityArgs.StartTunnelIfNeeded = $true
    }
    & (Join-Path $PSScriptRoot "00_windows_connectivity_test.ps1") @connectivityArgs
    exit $LASTEXITCODE
  }

  if (-not $SkipDetect) {
    Write-Host "[INFO] Detecting hardware and recommending model"
    & (Join-Path $PSScriptRoot "00_detect_hardware.ps1") -RepoPath $repoWindowsPath -WriteEnv
    if ($LASTEXITCODE -ne 0) {
      throw "Hardware detection failed"
    }
  }

  $setupArgs = @()
  if ($Yes) { $setupArgs += "--yes" }
  if ($SkipGateway) { $setupArgs += "--skip-gateway" }
  if ($SkipDetect) { $setupArgs += "--skip-detect" }

  $linuxCommand = "cd '$repoWslPath' && bash scripts/00_run_full_setup.sh $($setupArgs -join ' ')"

  Write-Host "[INFO] Running full Linux setup from Windows launcher"
  Invoke-WslCommand -Command $linuxCommand

  Write-Host "[INFO] Running Windows-side connectivity checks"
  if ($SkipGateway) {
    & (Join-Path $PSScriptRoot "00_windows_connectivity_test.ps1") -RepoPath $repoWindowsPath
  } else {
    $connectivityArgs = @{
      RepoPath = $repoWindowsPath
      RequireGateway = $true
      WriteBridgeStamp = $true
    }
    if (-not $SkipSecureTunnel) {
      $connectivityArgs.StartTunnelIfNeeded = $true
    }
    & (Join-Path $PSScriptRoot "00_windows_connectivity_test.ps1") @connectivityArgs
  }
  if ($LASTEXITCODE -ne 0) {
    $wslHealthy = Test-WslSideHealth -RepoWslPath $repoWslPath -RequireGateway:(!$SkipGateway)
    if ($wslHealthy -and -not $StrictWindowsBridge) {
      $networkingMode = Get-WslNetworkingMode
      Write-Host "[WARN] Windows-side bridge checks failed, but services are healthy inside WSL."
      if ($networkingMode -eq "mirrored") {
        Write-Host "[WARN] networkingMode=mirrored detected in .wslconfig; Windows localhost reachability may be restricted for localhost-only WSL binds."
      }
      Write-Host "[WARN] Use VS Code Remote - WSL, or rerun without -SkipSecureTunnel so the launcher can establish a secure localhost tunnel automatically."
    } else {
      throw "Windows-side connectivity checks failed"
    }
  }

  Write-Host "[PASS] Windows launcher completed successfully"
  Write-Host "[INFO] If gateway was started, open http://127.0.0.1:18789/"
} catch {
  Write-Host "[FAIL] $($_.Exception.Message)"
  exit 1
}
