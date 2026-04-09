param(
  [ValidateSet("Start", "Stop", "Status", "Restart")]
  [string]$Action = "Status",
  [string]$RepoPath,
  [string]$StatePath,
  [string]$LogPath,
  [string]$ListenAddress = "127.0.0.1",
  [int]$ListenPort = 18789,
  [int]$WslTargetPort = 18789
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
    $drive = $Matches.drive.ToLowerInvariant()
    $rest = $Matches.rest -replace '\\','/'
    return "/mnt/$drive/$rest"
  }

  throw "Unsupported path format for WSL conversion: $WindowsPath"
}

function Resolve-OptionalPath {
  param(
    [string]$Path,
    [string]$RepoRoot,
    [string]$DefaultRelativePath
  )

  if ([string]::IsNullOrWhiteSpace($Path)) {
    return (Join-Path $RepoRoot $DefaultRelativePath)
  }

  if ([System.IO.Path]::IsPathRooted($Path)) {
    return $Path
  }

  return (Join-Path $RepoRoot $Path)
}

function Get-TunnelState {
  param([string]$Path)

  if (-not (Test-Path $Path)) {
    return $null
  }

  try {
    return (Get-Content $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop)
  } catch {
    return $null
  }
}

function Get-LiveTunnelProcess {
  param([string]$Path)

  $state = Get-TunnelState -Path $Path
  if (-not $state -or -not $state.pid) {
    return $null
  }

  try {
    return (Get-Process -Id ([int]$state.pid) -ErrorAction Stop)
  } catch {
    return $null
  }
}

function Remove-TunnelState {
  param([string]$Path)

  if (Test-Path $Path) {
    Remove-Item -Path $Path -Force -ErrorAction SilentlyContinue
  }
}

function Test-LocalGatewayReachable {
  param(
    [string]$Address,
    [int]$Port
  )

  $uri = "http://{0}:{1}/" -f $Address, $Port
  try {
    $response = Invoke-WebRequest -Uri $uri -TimeoutSec 3 -UseBasicParsing
    return ($response.StatusCode -ge 200)
  } catch {
    if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
      return $true
    }

    return $false
  }
}

function Test-LocalGatewayReachableWithRetries {
  param(
    [string]$Address,
    [int]$Port,
    [int]$Attempts = 3,
    [int]$DelayMilliseconds = 500
  )

  for ($attempt = 1; $attempt -le $Attempts; $attempt += 1) {
    if (Test-LocalGatewayReachable -Address $Address -Port $Port) {
      return $true
    }

    if ($attempt -lt $Attempts) {
      Start-Sleep -Milliseconds $DelayMilliseconds
    }
  }

  return $false
}

function Start-TunnelWorker {
  param(
    [string]$WorkerPath,
    [string]$ResolvedStatePath,
    [string]$ResolvedLogPath,
    [string]$ResolvedBridgeScriptWslPath,
    [string]$ResolvedListenAddress,
    [int]$ResolvedListenPort,
    [int]$ResolvedWslTargetPort
  )

  $nodePath = (Get-Command node -ErrorAction Stop).Source

  $arguments = @(
    $WorkerPath,
    "--state-path", $ResolvedStatePath,
    "--log-path", $ResolvedLogPath,
    "--bridge-script-wsl-path", $ResolvedBridgeScriptWslPath,
    "--listen-address", $ResolvedListenAddress,
    "--listen-port", $ResolvedListenPort,
    "--wsl-target-port", $ResolvedWslTargetPort
  )

  return (Start-Process -FilePath $nodePath -ArgumentList $arguments -WindowStyle Hidden -PassThru)
}

$repoRoot = Resolve-RepoPath -InputPath $RepoPath
$resolvedStatePath = Resolve-OptionalPath -Path $StatePath -RepoRoot $repoRoot -DefaultRelativePath ".security\windows-gateway-tunnel.json"
$resolvedLogPath = Resolve-OptionalPath -Path $LogPath -RepoRoot $repoRoot -DefaultRelativePath ".security\windows-gateway-tunnel.log"
$workerPath = Join-Path $PSScriptRoot "00_windows_gateway_tunnel_worker.js"
$bridgeScriptWslPath = Convert-ToWslPath -WindowsPath (Join-Path $repoRoot "scripts\00_wsl_socket_stdio_bridge.py")

switch ($Action) {
  "Stop" {
    $liveProcess = Get-LiveTunnelProcess -Path $resolvedStatePath
    if ($liveProcess) {
      Stop-Process -Id $liveProcess.Id -Force
      Write-Host "[PASS] Stopped secure tunnel process $($liveProcess.Id)"
    } else {
      Write-Host "[INFO] No running secure tunnel was found"
    }

    Remove-TunnelState -Path $resolvedStatePath
    exit 0
  }
  "Status" {
    $state = Get-TunnelState -Path $resolvedStatePath
    $liveProcess = Get-LiveTunnelProcess -Path $resolvedStatePath

    if ($liveProcess -and $state) {
      $reachable = Test-LocalGatewayReachableWithRetries -Address $state.listenAddress -Port ([int]$state.listenPort)
      Write-Host "[INFO] Secure tunnel is running"
      Write-Host "[INFO] PID: $($liveProcess.Id)"
      Write-Host "[INFO] Local URL: http://$($state.listenAddress):$($state.listenPort)/"
      if ($reachable) {
        Write-Host "[PASS] Windows localhost endpoint is reachable"
      } else {
        Write-Host "[WARN] Tunnel process is running but localhost endpoint is not responding yet"
      }
      exit 0
    }

    Write-Host "[INFO] Secure tunnel is not running"
    if ($state) {
      Write-Host "[WARN] Removing stale tunnel state: $resolvedStatePath"
      Remove-TunnelState -Path $resolvedStatePath
    }
    exit 1
  }
  "Restart" {
    $liveProcess = Get-LiveTunnelProcess -Path $resolvedStatePath
    if ($liveProcess) {
      Stop-Process -Id $liveProcess.Id -Force
      Remove-TunnelState -Path $resolvedStatePath
    }
  }
}

if (-not (Test-Path $workerPath)) {
  throw "Tunnel worker script not found: $workerPath"
}

$liveProcess = Get-LiveTunnelProcess -Path $resolvedStatePath
if ($liveProcess) {
  Write-Host "[PASS] Secure tunnel is already running (PID $($liveProcess.Id))"
  exit 0
}

if (Test-LocalGatewayReachableWithRetries -Address $ListenAddress -Port $ListenPort) {
  Write-Host "[PASS] Windows localhost endpoint is already reachable at http://$ListenAddress`:$ListenPort/"
  exit 0
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $resolvedStatePath) | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $resolvedLogPath) | Out-Null
Remove-TunnelState -Path $resolvedStatePath

$workerProcess = Start-TunnelWorker -WorkerPath $workerPath -ResolvedStatePath $resolvedStatePath -ResolvedLogPath $resolvedLogPath -ResolvedBridgeScriptWslPath $bridgeScriptWslPath -ResolvedListenAddress $ListenAddress -ResolvedListenPort $ListenPort -ResolvedWslTargetPort $WslTargetPort

$deadline = [DateTime]::UtcNow.AddSeconds(15)
while ([DateTime]::UtcNow -lt $deadline) {
  $state = Get-TunnelState -Path $resolvedStatePath
  if ($state -and (Get-LiveTunnelProcess -Path $resolvedStatePath)) {
    if (Test-LocalGatewayReachableWithRetries -Address $ListenAddress -Port $ListenPort) {
      Write-Host "[PASS] Secure tunnel started: http://$ListenAddress`:$ListenPort/"
      exit 0
    }
  }

  [System.Threading.Thread]::Sleep(250)
}

if ($workerProcess -and -not $workerProcess.HasExited) {
  Write-Host "[WARN] Tunnel worker started (PID $($workerProcess.Id)) but localhost is not reachable yet. Check $resolvedLogPath"
  exit 1
}

throw "Secure tunnel failed to start. Check $resolvedLogPath"