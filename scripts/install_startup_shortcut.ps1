# Create desktop and login-startup shortcuts for the portable FinIntel package.
# Run from "Install autostart.bat" or:
#   powershell -ExecutionPolicy Bypass -File scripts\install_startup_shortcut.ps1

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$startBat = Join-Path $root "Start FinIntel.bat"
if (-not (Test-Path $startBat)) {
    throw "Start FinIntel.bat was not found next to this package."
}

$shell = New-Object -ComObject WScript.Shell
$icon = Join-Path $root "app\static\finintel.ico"

$desktop = [Environment]::GetFolderPath("Desktop")
$desktopLink = Join-Path $desktop "FinIntel.lnk"
$sc = $shell.CreateShortcut($desktopLink)
$sc.TargetPath = $startBat
$sc.WorkingDirectory = $root
$sc.WindowStyle = 1
$sc.Description = "Start FinIntel offline accounting"
if (Test-Path $icon) { $sc.IconLocation = $icon }
$sc.Save()

$startup = [Environment]::GetFolderPath("Startup")
$startupLink = Join-Path $startup "FinIntel.lnk"
$sc = $shell.CreateShortcut($startupLink)
$sc.TargetPath = $startBat
$sc.Arguments = "--no-browser"
$sc.WorkingDirectory = $root
$sc.WindowStyle = 7
$sc.Description = "Start FinIntel at login (minimized, no browser)"
if (Test-Path $icon) { $sc.IconLocation = $icon }
$sc.Save()

# Remove shortcuts created by the previous ARTHIVIO brand.
foreach ($legacy in @((Join-Path $desktop "ARTHIVIO.lnk"),
                     (Join-Path $startup "ARTHIVIO.lnk"))) {
    if (Test-Path $legacy) { Remove-Item -LiteralPath $legacy -Force }
}

Write-Host "Created:"
Write-Host "  $desktopLink"
Write-Host "  $startupLink"
Write-Host ""
Write-Host "FinIntel will start minimized at your next Windows login."
Write-Host "Use the desktop shortcut to open it, or browse to http://127.0.0.1:8000/"
