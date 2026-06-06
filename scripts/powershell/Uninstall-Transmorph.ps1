param(
  [Parameter(Mandatory = $true)]
  [string]$WowPath,
  [string]$PatchName = "PATCH-Z.MPQ",
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
)

$ErrorActionPreference = "Stop"

$addonTarget = Join-Path $WowPath "Interface\AddOns\TransmorphLite"
$mpqTarget = Join-Path $WowPath ("Data\" + $PatchName)
$removedRoot = Join-Path $ProjectRoot "runtime\install_state\removed"
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$removedDir = Join-Path $removedRoot $stamp
New-Item -ItemType Directory -Force -Path $removedDir | Out-Null

if (Test-Path $addonTarget) {
  Move-Item -LiteralPath $addonTarget -Destination (Join-Path $removedDir "TransmorphLite") -Force
  Write-Host "Addon desactivado."
}

if (Test-Path $mpqTarget) {
  Move-Item -LiteralPath $mpqTarget -Destination (Join-Path $removedDir $PatchName) -Force
  Write-Host "MPQ desactivado."
}
