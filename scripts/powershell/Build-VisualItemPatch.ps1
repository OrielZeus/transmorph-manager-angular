param(
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [string]$BaseItemDbc = "D:\Firestorm\WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\Item.dbc",
  [string]$ReplacementsCsv = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) "data\replacements.csv"),
  [string]$MpqEditor = "D:\Firestorm\WoW_335a_esES_patch_builder\MPQEditor.exe"
)

$ErrorActionPreference = "Stop"

function Read-Int32LE {
  param([byte[]]$Bytes, [int]$Offset)
  return [BitConverter]::ToInt32($Bytes, $Offset)
}

function Write-Int32LE {
  param([byte[]]$Bytes, [int]$Offset, [int]$Value)
  $valueBytes = [BitConverter]::GetBytes($Value)
  [Array]::Copy($valueBytes, 0, $Bytes, $Offset, 4)
}

function Is-Enabled {
  param([string]$Value)
  return @("1", "true", "yes", "si", "sí", "on", "enabled") -contains (($Value -as [string]).Trim().ToLowerInvariant())
}

function Resolve-ExistingPath {
  param([string]$CurrentPath, [string]$FallbackRelativePath)
  if (Test-Path -LiteralPath $CurrentPath) {
    return $CurrentPath
  }
  $candidateRoots = @(
    (Split-Path -Parent $ProjectRoot),
    (Split-Path -Parent (Split-Path -Parent $ProjectRoot))
  )
  foreach ($root in $candidateRoots) {
    $fallback = Join-Path $root $FallbackRelativePath
    if (Test-Path -LiteralPath $fallback) {
      return $fallback
    }
  }
  return $CurrentPath
}

$BaseItemDbc = Resolve-ExistingPath $BaseItemDbc "WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\Item.dbc"
$MpqEditor = Resolve-ExistingPath $MpqEditor "WoW_335a_esES_patch_builder\MPQEditor.exe"

if (-not (Test-Path $BaseItemDbc)) {
  throw "No existe Item.dbc base: $BaseItemDbc"
}
if (-not (Test-Path $ReplacementsCsv)) {
  throw "No existe CSV de reemplazos: $ReplacementsCsv"
}
if (-not (Test-Path $MpqEditor)) {
  throw "No existe MPQEditor: $MpqEditor"
}

$originalBytes = [IO.File]::ReadAllBytes($BaseItemDbc)
$bytes = [byte[]]::new($originalBytes.Length)
[Array]::Copy($originalBytes, $bytes, $originalBytes.Length)
$magic = [Text.Encoding]::ASCII.GetString($originalBytes, 0, 4)
if ($magic -ne "WDBC") {
  throw "Item.dbc no parece WDBC. Magic: $magic"
}

$recordCount = Read-Int32LE $originalBytes 4
$fieldCount = Read-Int32LE $originalBytes 8
$recordSize = Read-Int32LE $originalBytes 12
$recordsStart = 20

if ($fieldCount -lt 8 -or $recordSize -lt 32) {
  throw "Estructura Item.dbc inesperada. Fields=$fieldCount RecordSize=$recordSize"
}

$index = @{}
for ($i = 0; $i -lt $recordCount; $i++) {
  $offset = $recordsStart + ($i * $recordSize)
  $id = Read-Int32LE $originalBytes $offset
  $index[$id] = $offset
}

$rows = Import-Csv -LiteralPath $ReplacementsCsv
$applied = New-Object System.Collections.Generic.List[string]
$skipped = New-Object System.Collections.Generic.List[string]

foreach ($row in $rows) {
  if (-not (Is-Enabled $row.enabled)) {
    $skipped.Add("disabled: $($row.sourceItemId) -> $($row.visualItemId)") | Out-Null
    continue
  }

  $sourceId = [int]$row.sourceItemId
  $visualId = [int]$row.visualItemId
  if (-not $index.ContainsKey($sourceId)) {
    $skipped.Add("missing source: $sourceId") | Out-Null
    continue
  }
  $sourceOffset = [int]$index[$sourceId]
  $hasVisualItem = $index.ContainsKey($visualId)
  $visualOffset = if ($hasVisualItem) { [int]$index[$visualId] } else { -1 }

  $manualDisplay = $null
  if ((Get-Member -InputObject $row -Name visualDisplayId -MemberType NoteProperty) -and $row.visualDisplayId) {
    $manualDisplay = [int]$row.visualDisplayId
  }
  if (-not $hasVisualItem -and -not $manualDisplay) {
    $skipped.Add("missing visual item and visualDisplayId: $visualId") | Out-Null
    continue
  }

  $visualDisplayId = if ($manualDisplay) { $manualDisplay } else { Read-Int32LE $originalBytes ($visualOffset + (5 * 4)) }
  $visualInventoryType = if ($hasVisualItem) { Read-Int32LE $originalBytes ($visualOffset + (6 * 4)) } else { Read-Int32LE $originalBytes ($sourceOffset + (6 * 4)) }
  $visualSheath = if ($hasVisualItem) { Read-Int32LE $originalBytes ($visualOffset + (7 * 4)) } else { Read-Int32LE $originalBytes ($sourceOffset + (7 * 4)) }

  if ($hasVisualItem -and (Get-Member -InputObject $row -Name copyClass -MemberType NoteProperty) -and (Is-Enabled $row.copyClass)) {
    $visualClass = Read-Int32LE $originalBytes ($visualOffset + (1 * 4))
    Write-Int32LE $bytes ($sourceOffset + (1 * 4)) $visualClass
  }
  if ($hasVisualItem -and (Get-Member -InputObject $row -Name copySubclass -MemberType NoteProperty) -and (Is-Enabled $row.copySubclass)) {
    $visualSubclass = Read-Int32LE $originalBytes ($visualOffset + (2 * 4))
    Write-Int32LE $bytes ($sourceOffset + (2 * 4)) $visualSubclass
  }
  if ($hasVisualItem -and (Get-Member -InputObject $row -Name copySoundOverrideSubclass -MemberType NoteProperty) -and (Is-Enabled $row.copySoundOverrideSubclass)) {
    $visualSoundOverrideSubclass = Read-Int32LE $originalBytes ($visualOffset + (3 * 4))
    Write-Int32LE $bytes ($sourceOffset + (3 * 4)) $visualSoundOverrideSubclass
  }
  if (Is-Enabled $row.copyDisplayId) {
    Write-Int32LE $bytes ($sourceOffset + (5 * 4)) $visualDisplayId
  }
  if (Is-Enabled $row.copyInventoryType) {
    Write-Int32LE $bytes ($sourceOffset + (6 * 4)) $visualInventoryType
  }
  if (Is-Enabled $row.copySheath) {
    Write-Int32LE $bytes ($sourceOffset + (7 * 4)) $visualSheath
  }

  $applied.Add("$sourceId -> $visualId display=$visualDisplayId inv=$visualInventoryType sheath=$visualSheath $($row.note)") | Out-Null
}

$sourceDir = Join-Path $ProjectRoot "runtime\mpq\visual_source\DBFilesClient"
$buildDir = Join-Path $ProjectRoot "runtime\mpq\build"
$outputDbc = Join-Path $sourceDir "Item.dbc"
$outputMpq = Join-Path $buildDir "patch-Transmorph.MPQ"

New-Item -ItemType Directory -Force -Path $sourceDir | Out-Null
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
[IO.File]::WriteAllBytes($outputDbc, $bytes)

if (Test-Path $outputMpq) {
  $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
  Copy-Item -LiteralPath $outputMpq -Destination "$outputMpq.backup_$stamp" -Force
  Remove-Item -LiteralPath $outputMpq -Force
}

& $MpqEditor new $outputMpq | Out-Null
& $MpqEditor add $outputMpq $sourceDir "DBFilesClient" /r | Out-Null
& $MpqEditor compact $outputMpq | Out-Null

[pscustomobject]@{
  Patch = $outputMpq
  ItemDbc = $outputDbc
  Applied = $applied
  Skipped = $skipped
}
