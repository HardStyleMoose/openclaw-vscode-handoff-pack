param(
  [string]$RepoPath,
  [string]$ShortcutFolder
)

$ErrorActionPreference = "Stop"

function Resolve-RepoPath {
  param([string]$InputPath)

  if ([string]::IsNullOrWhiteSpace($InputPath)) {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
  }

  return (Resolve-Path $InputPath).Path
}

function New-AppShortcut {
  param(
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$true)][string]$TargetPath,
    [Parameter(Mandatory=$true)][string]$Arguments,
    [Parameter(Mandatory=$true)][string]$WorkingDirectory,
    [string]$IconPath,
    [Parameter(Mandatory=$true)]$Shell,
    [Parameter(Mandatory=$true)][string]$OutputFolder
  )

  $shortcutPath = Join-Path $OutputFolder ("$Name.lnk")
  $shortcut = $Shell.CreateShortcut($shortcutPath)
  $shortcut.TargetPath = $TargetPath
  $shortcut.Arguments = $Arguments
  $shortcut.WorkingDirectory = $WorkingDirectory
  if (-not [string]::IsNullOrWhiteSpace($IconPath) -and (Test-Path $IconPath)) {
    $shortcut.IconLocation = "$IconPath,0"
  }
  $shortcut.Save()
  Write-Host "[PASS] Shortcut created: $shortcutPath"
}

$repoRoot = Resolve-RepoPath -InputPath $RepoPath
if ([string]::IsNullOrWhiteSpace($ShortcutFolder)) {
  $ShortcutFolder = Join-Path $HOME "Desktop\OpenClaw Shortcuts"
}

$iconDir = Join-Path $repoRoot "Allin1-setup-etc-icons"
$setupIcon = Join-Path $iconDir "Setup_icon.ico"
$dashboardIcon = Join-Path $iconDir "Dashboard_icon.ico"
$controlPanelIcon = Join-Path $iconDir "Control_Panel_icon.ico"

$launcherScript = Join-Path $repoRoot "scripts\00_windows_launcher.ps1"
$connectivityScript = Join-Path $repoRoot "scripts\00_windows_connectivity_test.ps1"
$powershellExe = (Get-Command powershell.exe -ErrorAction Stop).Source

New-Item -ItemType Directory -Force -Path $ShortcutFolder | Out-Null

$shell = New-Object -ComObject WScript.Shell

New-AppShortcut -Name "OpenClaw Setup Auto" -TargetPath $powershellExe -Arguments "-ExecutionPolicy Bypass -NoProfile -File `"$launcherScript`" -Yes" -WorkingDirectory $repoRoot -IconPath $setupIcon -Shell $shell -OutputFolder $ShortcutFolder
New-AppShortcut -Name "OpenClaw Dashboard" -TargetPath $powershellExe -Arguments "-NoProfile -Command `"Start-Process 'http://127.0.0.1:18789/'`"" -WorkingDirectory $repoRoot -IconPath $dashboardIcon -Shell $shell -OutputFolder $ShortcutFolder
New-AppShortcut -Name "OpenClaw Control Panel Check" -TargetPath $powershellExe -Arguments "-ExecutionPolicy Bypass -NoProfile -File `"$connectivityScript`" -RepoPath `"$repoRoot`" -RequireGateway -WriteBridgeStamp" -WorkingDirectory $repoRoot -IconPath $controlPanelIcon -Shell $shell -OutputFolder $ShortcutFolder

Write-Host "[INFO] Shortcuts are ready in: $ShortcutFolder"
