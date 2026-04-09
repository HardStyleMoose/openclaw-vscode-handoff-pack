[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidAssignmentToAutomaticVariable', '', Justification='False positive in this script')]
#pragma warning disable PSAvoidAssignmentToAutomaticVariable
param(
  [string]$RepoPath,
  [switch]$WriteEnv,
  [switch]$Quiet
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

function Get-WslNetworkingMode {
  try {
    $wslConfigPath = Join-Path $HOME ".wslconfig"
    if (-not (Test-Path $wslConfigPath)) {
      return "default"
    }

    foreach ($line in (Get-Content $wslConfigPath -ErrorAction Stop)) {
      if ($line -match '^\s*networkingMode\s*=\s*(.+?)\s*$') {
        return $Matches[1].Trim().ToLowerInvariant()
      }
    }
  } catch {
    return "unknown"
  }

  return "default"
}

function Write-JsonFile {
  param(
    [Parameter(Mandatory=$true)][string]$Path,
    [Parameter(Mandatory=$true)]$Object
  )

  $parent = Split-Path -Parent $Path
  if (-not [string]::IsNullOrWhiteSpace($parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
  }

  $Object | ConvertTo-Json -Depth 8 | Set-Content -Path $Path -Encoding UTF8
}

$repoRoot = Resolve-RepoPath -InputPath $RepoPath
$repoWslPath = Convert-ToWslPath -WindowsPath $repoRoot

$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$system = Get-CimInstance Win32_ComputerSystem
$gpus = Get-CimInstance Win32_VideoController | Select-Object Name, AdapterRAM
$networkingMode = Get-WslNetworkingMode

$winSpec = [ordered]@{
  generatedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
  host = $env:COMPUTERNAME
  cpuModel = $cpu.Name
  cpuLogicalProcessors = $cpu.NumberOfLogicalProcessors
  ramMb = [int]([math]::Round($system.TotalPhysicalMemory / 1MB))
  networkingMode = $networkingMode
  gpus = @()
}

foreach ($gpu in $gpus) {
  $winSpec.gpus += [ordered]@{
    name = $gpu.Name
    adapterRamMb = if ($gpu.AdapterRAM) { [int]([math]::Round($gpu.AdapterRAM / 1MB)) } else { 0 }
  }
}

$winSpecPath = Join-Path $repoRoot ".security\windows-host-spec.json"
Write-JsonFile -Path $winSpecPath -Object $winSpec
Remove-Item -Path (Join-Path $repoRoot ".security\windows-host-profile.json") -ErrorAction SilentlyContinue

$detectCmd = "cd '$repoWslPath' && bash scripts/00_detect_hardware.sh"
if ($WriteEnv) {
  $detectCmd += " --write-env"
}
if ($Quiet) {
  $detectCmd += " --quiet"
}

wsl bash -lc $detectCmd
if ($LASTEXITCODE -ne 0) {
  throw "WSL hardware detection failed"
}

if (-not $Quiet) {
  $wslSpecPath = Join-Path $repoRoot ".security\hardware-spec.json"
  if (Test-Path $wslSpecPath) {
    $wslSpec = Get-Content -Raw $wslSpecPath | ConvertFrom-Json
    Write-Host "[INFO] Windows host RAM: $($winSpec.ramMb) MB"
    Write-Host "[INFO] WSL detected RAM: $($wslSpec.host.ramMb) MB"
    Write-Host "[INFO] Recommended model: $($wslSpec.recommendation.recommendedModel)"
    Write-Host "[INFO] Selected model: $($wslSpec.recommendation.selectedModel) (source: $($wslSpec.recommendation.source))"
  }

  Write-Host "[PASS] Hardware detection complete"
  Write-Host "[INFO] Windows host spec: $winSpecPath"
}
#pragma warning restore PSAvoidAssignmentToAutomaticVariable
