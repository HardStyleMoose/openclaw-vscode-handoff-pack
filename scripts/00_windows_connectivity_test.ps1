param(
  [string]$RepoPath,
  [string]$EnvFilePath,
  [string]$OllamaUrl = "http://127.0.0.1:11434/api/version",
  [string]$GatewayUrl = "http://127.0.0.1:18789/",
  [string]$BridgeStampPath,
  [string]$TunnelStatePath,
  [int]$TimeoutSeconds = 10,
  [switch]$RequireGateway,
  [switch]$StartTunnelIfNeeded,
  [switch]$WriteBridgeStamp
)

$ErrorActionPreference = "Stop"

function Resolve-RepoPath {
  param([string]$InputPath)

  if ([string]::IsNullOrWhiteSpace($InputPath)) {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
  }

  return (Resolve-Path $InputPath).Path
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

function Import-DotEnv {
  param([string]$Path)

  $result = @{}
  if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path $Path)) {
    return $result
  }

  foreach ($rawLine in (Get-Content $Path -ErrorAction Stop)) {
    $line = $rawLine.Trim()
    if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
      continue
    }

    $parts = $line -split "=", 2
    if ($parts.Count -ne 2) {
      continue
    }

    $key = $parts[0].Trim()
    $value = $parts[1].Trim()
    if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) {
      $value = $value.Substring(1, $value.Length - 2)
    }

    if (-not [string]::IsNullOrWhiteSpace($key)) {
      $result[$key] = $value
    }
  }

  return $result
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

function Write-BridgeHealthStamp {
  param(
    [Parameter(Mandatory=$true)][string]$Path,
    [Parameter(Mandatory=$true)][string[]]$WslIps,
    [Parameter(Mandatory=$true)][string]$ResolvedOllamaUrl,
    [Parameter(Mandatory=$true)][string]$ResolvedGatewayUrl
  )

  try {
    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
      New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    $payload = [ordered]@{
      generatedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
      host = $env:COMPUTERNAME
      ollamaUrl = $ResolvedOllamaUrl
      gatewayUrl = $ResolvedGatewayUrl
      wslIps = $WslIps
      status = "ok"
    }

    $payload | ConvertTo-Json -Depth 4 | Set-Content -Path $Path -Encoding UTF8
    Protect-LocalFile -Path $Path
    Write-Host "[PASS] Bridge health stamp written: $Path"
  } catch {
    Write-Host "[WARN] Failed to write bridge health stamp: $($_.Exception.Message)"
  }
}

function Start-GatewayTunnel {
  param(
    [Parameter(Mandatory=$true)][string]$RepoRoot,
    [Parameter(Mandatory=$true)][string]$StatePath,
    [Parameter(Mandatory=$true)][string]$ResolvedGatewayUrl
  )

  $tunnelScriptPath = Join-Path $PSScriptRoot "00_windows_gateway_tunnel.ps1"
  if (-not (Test-Path $tunnelScriptPath)) {
    Write-Host "[WARN] Secure tunnel helper not found: $tunnelScriptPath"
    return $false
  }

  try {
    $gatewayUri = [System.Uri]$ResolvedGatewayUrl
    & $tunnelScriptPath -Action Start -RepoPath $RepoRoot -StatePath $StatePath -ListenPort $gatewayUri.Port -WslTargetPort $gatewayUri.Port
    return ($LASTEXITCODE -eq 0)
  } catch {
    Write-Host "[WARN] Failed to start secure tunnel: $($_.Exception.Message)"
    return $false
  }
}

function Get-WslIPv4Addresses {
  try {
    $raw = (wsl hostname -I 2>$null)
    if (-not $raw) {
      return @()
    }

    return ($raw -split '\s+' | Where-Object { $_ -match '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' })
  } catch {
    return @()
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

function Test-WslPortListening {
  param([Parameter(Mandatory=$true)][int]$Port)

  try {
    $rows = wsl ss -lnt 2>$null
    if (-not $rows) {
      return $false
    }

    foreach ($row in $rows) {
      if ($row -match ":$Port(\s|$)") {
        return $true
      }
    }
  } catch {
    return $false
  }

  return $false
}

function Get-UrlCandidates {
  param(
    [Parameter(Mandatory=$true)][string]$Url,
    [Parameter(Mandatory=$true)][string[]]$WslIps,
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$false)][switch]$Required
  )

  $candidates = New-Object System.Collections.Generic.List[string]
  $candidates.Add($Url)

  try {
    $uri = [System.Uri]$Url
    if ($uri.Host -in @('127.0.0.1', 'localhost')) {
      foreach ($ip in $WslIps) {
        $builder = [System.UriBuilder]::new($uri)
        $builder.Host = $ip
        $candidate = $builder.Uri.AbsoluteUri
        if (-not $candidates.Contains($candidate)) {
          $candidates.Add($candidate)
        }
      }
    }
  } catch {
    Write-Host "[WARN] Could not parse URL for $Name fallback handling: $($_.Exception.Message)"
  }

  return $candidates
}

function Test-UrlCandidates {
  param(
    [Parameter(Mandatory=$true)][string[]]$Urls,
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$false)][switch]$Required
  )

  $lastError = $null
  foreach ($url in $Urls) {
    Write-Host "[INFO] Testing $Name at $url"
    try {
      $response = Invoke-WebRequest -Uri $url -TimeoutSec $TimeoutSeconds -UseBasicParsing
      Write-Host "[PASS] $Name reachable (HTTP $($response.StatusCode))"
      return $true
    } catch {
      $statusCode = $null
      if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
        $statusCode = [int]$_.Exception.Response.StatusCode
      }

      if ($statusCode) {
        Write-Host "[PASS] $Name reachable (HTTP $statusCode)"
        return $true
      }

      $lastError = $_.Exception.Message
    }
  }

  if ($Required) {
    Write-Host "[FAIL] $Name is not reachable: $lastError"
    return $false
  }

  Write-Host "[INFO] $Name is not reachable yet (this may be expected before gateway start): $lastError"
  return $true
}

$repoRoot = Resolve-RepoPath -InputPath $RepoPath
if ([string]::IsNullOrWhiteSpace($EnvFilePath)) {
  $EnvFilePath = Join-Path $repoRoot ".env"
}

$envSettings = Import-DotEnv -Path $EnvFilePath
if ((-not $PSBoundParameters.ContainsKey('OllamaUrl')) -and $envSettings.ContainsKey('OLLAMA_URL')) {
  $OllamaUrl = $envSettings['OLLAMA_URL']
}
if ((-not $PSBoundParameters.ContainsKey('GatewayUrl')) -and $envSettings.ContainsKey('OPENCLAW_GATEWAY_URL')) {
  $GatewayUrl = $envSettings['OPENCLAW_GATEWAY_URL']
}
if ((-not $PSBoundParameters.ContainsKey('TimeoutSeconds')) -and $envSettings.ContainsKey('CONNECTIVITY_TIMEOUT_SECONDS')) {
  $parsedTimeout = 0
  if ([int]::TryParse($envSettings['CONNECTIVITY_TIMEOUT_SECONDS'], [ref]$parsedTimeout) -and $parsedTimeout -gt 0) {
    $TimeoutSeconds = $parsedTimeout
  }
}
if (-not $PSBoundParameters.ContainsKey('BridgeStampPath')) {
  if ($envSettings.ContainsKey('OPENCLAW_WINDOWS_BRIDGE_STAMP')) {
    $BridgeStampPath = $envSettings['OPENCLAW_WINDOWS_BRIDGE_STAMP']
  } else {
    $BridgeStampPath = Join-Path $repoRoot ".security\windows-bridge-health.json"
  }
}

$BridgeStampPath = Resolve-OptionalPath -Path $BridgeStampPath -RepoRoot $repoRoot -DefaultRelativePath ".security\windows-bridge-health.json"

if (-not $PSBoundParameters.ContainsKey('TunnelStatePath')) {
  if ($envSettings.ContainsKey('OPENCLAW_WINDOWS_TUNNEL_STATE')) {
    $TunnelStatePath = $envSettings['OPENCLAW_WINDOWS_TUNNEL_STATE']
  } else {
    $TunnelStatePath = ".security\windows-gateway-tunnel.json"
  }
}

$TunnelStatePath = Resolve-OptionalPath -Path $TunnelStatePath -RepoRoot $repoRoot -DefaultRelativePath ".security\windows-gateway-tunnel.json"

Write-Host "[INFO] Windows to WSL localhost bridge check"
$wslIps = Get-WslIPv4Addresses
if ($wslIps.Count -gt 0) {
  Write-Host "[INFO] WSL IPv4 candidates: $($wslIps -join ', ')"
}

$ollamaUrls = Get-UrlCandidates -Url $OllamaUrl -WslIps $wslIps -Name "Ollama API" -Required
$ollamaOk = Test-UrlCandidates -Urls $ollamaUrls -Name "Ollama API" -Required
$gatewayRequired = $false
if ($RequireGateway) {
  $gatewayRequired = $true
}

$gatewayUrls = Get-UrlCandidates -Url $GatewayUrl -WslIps $wslIps -Name "OpenClaw gateway" -Required:$gatewayRequired
$gatewayOk = Test-UrlCandidates -Urls $gatewayUrls -Name "OpenClaw gateway" -Required:$gatewayRequired

if ($gatewayRequired -and -not $gatewayOk) {
  try {
    $gatewayUri = [System.Uri]$GatewayUrl
    $gatewayPort = $gatewayUri.Port
    $wslGatewayListening = Test-WslPortListening -Port $gatewayPort
    $networkingMode = Get-WslNetworkingMode

    if ($wslGatewayListening) {
      Write-Host "[WARN] Gateway is listening inside WSL on port $gatewayPort, but Windows cannot reach it."
      if ($networkingMode -eq "mirrored") {
        Write-Host "[WARN] Detected networkingMode=mirrored in .wslconfig; localhost bridging can be limited with localhost-only binds."
      }

      if ($StartTunnelIfNeeded) {
        Write-Host "[INFO] Attempting secure localhost tunnel to the WSL loopback gateway"
        if (Start-GatewayTunnel -RepoRoot $repoRoot -StatePath $TunnelStatePath -ResolvedGatewayUrl $GatewayUrl) {
          $gatewayOk = Test-UrlCandidates -Urls @($GatewayUrl) -Name "OpenClaw gateway" -Required:$gatewayRequired
        }
      }

      if (-not $gatewayOk) {
        Write-Host "[INFO] Use VS Code Remote - WSL for localhost access, or start the secure Windows tunnel: .\scripts\00_windows_gateway_tunnel.ps1 -Action Start"
      }
    }
  } catch {
    Write-Host "[WARN] Failed to collect advanced gateway diagnostics: $($_.Exception.Message)"
  }
}

if ($gatewayRequired -and $gatewayOk -and $WriteBridgeStamp) {
  Write-BridgeHealthStamp -Path $BridgeStampPath -WslIps $wslIps -ResolvedOllamaUrl $OllamaUrl -ResolvedGatewayUrl $GatewayUrl
}

if ($ollamaOk -and $gatewayOk) {
  Write-Host "[PASS] Connectivity checks completed"
  exit 0
}

Write-Host "[FAIL] Connectivity checks failed"
Write-Host "[INFO] Ensure VS Code is running in Remote - WSL and the Linux side setup scripts have passed"
exit 1
