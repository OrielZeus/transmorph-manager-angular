param(
  [ValidateSet("build", "install", "update", "rollback", "disable", "cleanup", "status")]
  [string]$Action = "update",
  [string]$WowPath = "D:\Firestorm\Ultimate WotLK Warmanes",
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [string]$PatchName = "PATCH-Z.MPQ",
  [string]$ReplacementsCsv = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) "data\replacements.csv"),
  [switch]$ClearCache
)

$ErrorActionPreference = "Stop"

$manifestPath = Join-Path $ProjectRoot "runtime\install_state\manifest.json"

function Read-Manifest {
  if (Test-Path $manifestPath) {
    return Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
  }
  return $null
}

function Remove-WowCache {
  param([string]$Path)
  $cache = Join-Path $Path "Cache"
  if (Test-Path $cache) {
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $target = Join-Path $Path ("Cache.TransmorphBackup_" + $stamp)
    Move-Item -LiteralPath $cache -Destination $target -Force
    Write-Host "Cache movida a: $target"
  } else {
    Write-Host "No hay Cache para limpiar."
  }
}

function Assert-WowClosed {
  param([string]$Path)
  $wowProcess = Get-Process Wow -ErrorAction SilentlyContinue | Where-Object { $_.Path -like (Join-Path $Path "*") }
  if ($wowProcess) {
    throw "WoW esta abierto en $Path. Cierra WoW antes de modificar MPQ, addon, cache o rollback."
  }
}

function Invoke-CheckedPowerShell {
  param([string[]]$Arguments)
  & powershell @Arguments | Out-Host
  if ($LASTEXITCODE -ne 0) {
    throw "Proceso PowerShell fallido con codigo $LASTEXITCODE"
  }
}

function Build-Patch {
  Invoke-CheckedPowerShell @("-ExecutionPolicy", "Bypass", "-File", (Join-Path $ProjectRoot "scripts\powershell\Build-VisualGraphicsPatch.ps1"), "-ProjectRoot", $ProjectRoot, "-ReplacementsCsv", $ReplacementsCsv)
}

function Install-Patch {
  Invoke-CheckedPowerShell @("-ExecutionPolicy", "Bypass", "-File", (Join-Path $ProjectRoot "scripts\powershell\Install-Transmorph.ps1"), "-WowPath", $WowPath, "-ProjectRoot", $ProjectRoot, "-PatchName", $PatchName, "-ReplacementsCsv", $ReplacementsCsv)
  if ($ClearCache) { Remove-WowCache $WowPath }
}

function Update-Patch {
  Assert-WowClosed $WowPath
  Build-Patch
  Install-Patch
}

function Disable-Patch {
  Assert-WowClosed $WowPath
  Invoke-CheckedPowerShell @("-ExecutionPolicy", "Bypass", "-File", (Join-Path $ProjectRoot "scripts\powershell\Uninstall-Transmorph.ps1"), "-WowPath", $WowPath, "-ProjectRoot", $ProjectRoot, "-PatchName", $PatchName)
  if ($ClearCache) { Remove-WowCache $WowPath }
}

function Cleanup-Patches {
  Invoke-CheckedPowerShell @("-ExecutionPolicy", "Bypass", "-File", (Join-Path $ProjectRoot "scripts\powershell\Cleanup-TransmorphPatches.ps1"), "-WowPath", $WowPath, "-ProjectRoot", $ProjectRoot, "-PatchName", $PatchName)
  if ($ClearCache) { Remove-WowCache $WowPath }
}

function Rollback-Patch {
  $manifest = Read-Manifest
  if (-not $manifest) {
    throw "No hay manifest para rollback: $manifestPath"
  }
  $backupDir = [string]$manifest.backupDir
  if (-not (Test-Path $backupDir)) {
    throw "No existe backupDir: $backupDir"
  }
  Assert-WowClosed ([string]$manifest.wowPath)

  $patchTarget = [string]$manifest.patchTarget
  $addonTarget = [string]$manifest.addonTarget
  $patchBackup = Join-Path $backupDir ([string]$manifest.patchName)
  $addonBackup = Join-Path $backupDir "TransmorphLite"

  if (Test-Path $patchTarget) {
    Remove-Item -LiteralPath $patchTarget -Force
  }
  if (Test-Path $patchBackup) {
    Copy-Item -LiteralPath $patchBackup -Destination $patchTarget -Force
    Write-Host "MPQ restaurado desde backup."
  } else {
    Write-Host "No habia MPQ anterior; patch actual removido."
  }

  if (Test-Path $addonTarget) {
    Remove-Item -LiteralPath $addonTarget -Recurse -Force
  }
  if (Test-Path $addonBackup) {
    Copy-Item -LiteralPath $addonBackup -Destination $addonTarget -Recurse -Force
    Write-Host "Addon restaurado desde backup."
  } else {
    Write-Host "No habia addon anterior; addon actual removido."
  }

  if ($ClearCache) { Remove-WowCache ([string]$manifest.wowPath) }
}

function Show-Status {
  $manifest = Read-Manifest
  if ($manifest) {
    $manifest | Format-List | Out-Host
  } else {
    Write-Host "Sin manifest instalado."
  }
  $patch = Join-Path $WowPath ("Data\" + $PatchName)
  if (Test-Path $patch) {
    Get-Item -LiteralPath $patch | Select-Object FullName,Length,LastWriteTime | Format-List | Out-Host
  } else {
    Write-Host "Patch no instalado: $patch"
  }
  $dataDir = Join-Path $WowPath "Data"
  if (-not (Test-Path $dataDir)) {
    Write-Host "Carpeta Data no encontrada: $dataDir"
    return
  }
  $legacy = Get-ChildItem -LiteralPath $dataDir -File | Where-Object {
    $_.Name -match '\.MPQ$' -and
    $_.Name -like "*Transmorph*" -and
    $_.Name -ne $PatchName
  }
  if ($legacy) {
    Write-Host "Advertencia: MPQ Transmorph duplicados activos:"
    $legacy | Select-Object FullName,Length,LastWriteTime | Format-List | Out-Host
  } else {
    Write-Host "Sin MPQ Transmorph duplicados activos."
  }
}

switch ($Action) {
  "build" { Build-Patch }
  "install" { Install-Patch }
  "update" { Update-Patch }
  "rollback" { Rollback-Patch }
  "disable" { Disable-Patch }
  "cleanup" { Cleanup-Patches }
  "status" { Show-Status }
}
