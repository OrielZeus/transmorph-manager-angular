param(
  [Parameter(Mandatory = $true)]
  [string]$WowPath,
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [string]$PatchName = "PATCH-Z.MPQ"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path (Join-Path $WowPath "Wow.exe"))) {
  throw "La ruta no parece una carpeta valida de WoW 3.3.5: $WowPath"
}

$wowProcess = Get-Process Wow -ErrorAction SilentlyContinue | Where-Object { $_.Path -like (Join-Path $WowPath "*") }
if ($wowProcess) {
  throw "WoW esta abierto. Cierra WoW antes de limpiar parches Transmorph duplicados."
}

$dataDir = Join-Path $WowPath "Data"
$targetPatch = Join-Path $dataDir $PatchName
$removedRoot = Join-Path $ProjectRoot "runtime\install_state\legacy_patches"
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$removedDir = Join-Path $removedRoot $stamp
$moved = @()

New-Item -ItemType Directory -Force -Path $removedDir | Out-Null

Get-ChildItem -LiteralPath $dataDir -File | Where-Object {
  $_.Name -match '\.MPQ$' -and
  $_.Name -like "*Transmorph*" -and
  $_.FullName -ne $targetPatch
} | ForEach-Object {
  $destination = Join-Path $removedDir ($_.Name + ".disabled")
  Move-Item -LiteralPath $_.FullName -Destination $destination -Force
  $moved += $_.Name
}

if ($moved.Count -eq 0) {
  Write-Host "No se encontraron MPQ Transmorph duplicados."
} else {
  Write-Host "MPQ Transmorph duplicados movidos a: $removedDir"
  $moved | ForEach-Object { Write-Host " - $_" }
}
