param(
  [Parameter(Mandatory = $true)]
  [string]$WowPath,
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [string]$PatchName = "PATCH-Z.MPQ",
  [string]$ReplacementsCsv = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) "data\replacements.csv")
)

$ErrorActionPreference = "Stop"

$addonSource = Join-Path $ProjectRoot "addon\TransmorphLite"
$mpqSource = Join-Path $ProjectRoot "runtime\mpq\build\patch-Transmorph.MPQ"
$addonTarget = Join-Path $WowPath "Interface\AddOns\TransmorphLite"
$mpqTarget = Join-Path $WowPath ("Data\" + $PatchName)
$installRoot = Join-Path $ProjectRoot "runtime\install_state"
$backupRoot = Join-Path $installRoot "backups"
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$backupDir = Join-Path $backupRoot $stamp
$cleanupScript = Join-Path $ProjectRoot "scripts\powershell\Cleanup-TransmorphPatches.ps1"

function Invoke-CheckedPowerShell {
  param([string[]]$Arguments)
  & powershell @Arguments | Out-Host
  if ($LASTEXITCODE -ne 0) {
    throw "Proceso PowerShell fallido con codigo $LASTEXITCODE"
  }
}

if (-not (Test-Path (Join-Path $WowPath "Wow.exe"))) {
  throw "La ruta no parece una carpeta valida de WoW 3.3.5: $WowPath"
}

if (-not (Test-Path $addonSource)) {
  throw "No existe el addon fuente: $addonSource"
}

$wowProcess = Get-Process Wow -ErrorAction SilentlyContinue | Where-Object { $_.Path -like (Join-Path $WowPath "*") }
if ($wowProcess) {
  throw "WoW esta abierto y puede bloquear $PatchName. Cierra WoW antes de instalar o actualizar Transmorph."
}

if (Test-Path $cleanupScript) {
  Invoke-CheckedPowerShell @("-ExecutionPolicy", "Bypass", "-File", $cleanupScript, "-WowPath", $WowPath, "-ProjectRoot", $ProjectRoot, "-PatchName", $PatchName)
}

New-Item -ItemType Directory -Force -Path (Split-Path $addonTarget -Parent) | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
if (Test-Path $addonTarget) {
  Move-Item -LiteralPath $addonTarget -Destination (Join-Path $backupDir "TransmorphLite") -Force
}
Copy-Item -LiteralPath $addonSource -Destination $addonTarget -Recurse -Force

if (Test-Path $mpqSource) {
  if (Test-Path $mpqTarget) {
    Copy-Item -LiteralPath $mpqTarget -Destination (Join-Path $backupDir $PatchName) -Force
  }
  Copy-Item -LiteralPath $mpqSource -Destination $mpqTarget -Force
  Write-Host "MPQ instalado: $mpqTarget"
} else {
  Write-Host "MPQ no instalado porque aun no existe: $mpqSource"
}

$manifest = [ordered]@{
  installedAt = (Get-Date).ToString("s")
  wowPath = $WowPath
  projectRoot = $ProjectRoot
  patchName = $PatchName
  patchTarget = $mpqTarget
  addonTarget = $addonTarget
  replacementsCsv = $ReplacementsCsv
  backupDir = $backupDir
  mpqSource = $mpqSource
}
$manifestPath = Join-Path $installRoot "manifest.json"
New-Item -ItemType Directory -Force -Path $installRoot | Out-Null
$manifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
Write-Host "Manifest actualizado: $manifestPath"
Write-Host "Addon instalado: $addonTarget"
