param(
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [string]$BaseItemDbc = "D:\Firestorm\WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\Item.dbc",
  [string]$BaseItemDisplayInfoDbc = "D:\Firestorm\WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\ItemDisplayInfo.dbc",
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
  [Array]::Copy([BitConverter]::GetBytes($Value), 0, $Bytes, $Offset, 4)
}

function Is-Enabled {
  param([string]$Value)
  return @("1", "true", "yes", "si", "sí", "on", "enabled") -contains (($Value -as [string]).Trim().ToLowerInvariant())
}

function Copy-Bytes {
  param([byte[]]$From, [int]$FromOffset, [byte[]]$To, [int]$ToOffset, [int]$Length)
  [Array]::Copy($From, $FromOffset, $To, $ToOffset, $Length)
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

function Build-DbcIndex {
  param([byte[]]$Bytes)
  $recordCount = Read-Int32LE $Bytes 4
  $recordSize = Read-Int32LE $Bytes 12
  $recordsStart = 20
  $index = @{}
  for ($i = 0; $i -lt $recordCount; $i++) {
    $offset = $recordsStart + ($i * $recordSize)
    $id = Read-Int32LE $Bytes $offset
    $index[$id] = $offset
  }
  return $index
}

$BaseItemDbc = Resolve-ExistingPath $BaseItemDbc "WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\Item.dbc"
$BaseItemDisplayInfoDbc = Resolve-ExistingPath $BaseItemDisplayInfoDbc "WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\ItemDisplayInfo.dbc"
$MpqEditor = Resolve-ExistingPath $MpqEditor "WoW_335a_esES_patch_builder\MPQEditor.exe"

foreach ($path in @($BaseItemDbc, $BaseItemDisplayInfoDbc, $ReplacementsCsv, $MpqEditor)) {
  if (-not (Test-Path $path)) {
    throw "No existe: $path"
  }
}

$itemOriginal = [IO.File]::ReadAllBytes($BaseItemDbc)
$itemBytes = [byte[]]::new($itemOriginal.Length)
Copy-Bytes $itemOriginal 0 $itemBytes 0 $itemOriginal.Length

$displayOriginal = [IO.File]::ReadAllBytes($BaseItemDisplayInfoDbc)
$displayBytes = [byte[]]::new($displayOriginal.Length)
Copy-Bytes $displayOriginal 0 $displayBytes 0 $displayOriginal.Length

if ([Text.Encoding]::ASCII.GetString($itemOriginal, 0, 4) -ne "WDBC") {
  throw "Item.dbc no parece WDBC"
}
if ([Text.Encoding]::ASCII.GetString($displayOriginal, 0, 4) -ne "WDBC") {
  throw "ItemDisplayInfo.dbc no parece WDBC"
}

$itemIndex = Build-DbcIndex $itemOriginal
$displayIndex = Build-DbcIndex $displayOriginal
$displayFieldCount = Read-Int32LE $displayOriginal 8
$displayRecordSize = Read-Int32LE $displayOriginal 12

$rows = Import-Csv -LiteralPath $ReplacementsCsv
$applied = New-Object System.Collections.Generic.List[string]
$skipped = New-Object System.Collections.Generic.List[string]

foreach ($row in $rows) {
  if (-not (Is-Enabled $row.enabled)) {
    $skipped.Add("disabled: $($row.sourceItemId) -> $($row.visualItemId)") | Out-Null
    continue
  }

  $sourceItemId = [int]$row.sourceItemId
  $visualItemId = [int]$row.visualItemId

  if (-not $itemIndex.ContainsKey($sourceItemId)) {
    $skipped.Add("missing source item: $sourceItemId") | Out-Null
    continue
  }
  if (-not $itemIndex.ContainsKey($visualItemId)) {
    $skipped.Add("missing visual item: $visualItemId") | Out-Null
    continue
  }

  $sourceItemOffset = [int]$itemIndex[$sourceItemId]
  $visualItemOffset = [int]$itemIndex[$visualItemId]
  $sourceDisplayId = Read-Int32LE $itemOriginal ($sourceItemOffset + (5 * 4))
  $visualDisplayId = Read-Int32LE $itemOriginal ($visualItemOffset + (5 * 4))

  if (-not $displayIndex.ContainsKey($sourceDisplayId)) {
    $skipped.Add("missing source display: item=$sourceItemId display=$sourceDisplayId") | Out-Null
    continue
  }
  if (-not $displayIndex.ContainsKey($visualDisplayId)) {
    $skipped.Add("missing visual display: item=$visualItemId display=$visualDisplayId") | Out-Null
    continue
  }

  # Item.dbc: swap only the pointer-level display id. Keep item behavior untouched.
  Write-Int32LE $itemBytes ($sourceItemOffset + (5 * 4)) $visualDisplayId

  # ItemDisplayInfo.dbc: copy the graphical payload from visual display to source display,
  # but keep the source display ID field intact.
  $sourceDisplayOffset = [int]$displayIndex[$sourceDisplayId]
  $visualDisplayOffset = [int]$displayIndex[$visualDisplayId]
  $payloadOffset = 4
  $payloadLength = $displayRecordSize - 4
  Copy-Bytes $displayOriginal ($visualDisplayOffset + $payloadOffset) $displayBytes ($sourceDisplayOffset + $payloadOffset) $payloadLength

  $applied.Add("item $sourceItemId display $sourceDisplayId now uses visual item $visualItemId display $visualDisplayId; display payload copied") | Out-Null
}

$sourceDir = Join-Path $ProjectRoot "runtime\mpq\visual_source\DBFilesClient"
$buildDir = Join-Path $ProjectRoot "runtime\mpq\build"
$outputItemDbc = Join-Path $sourceDir "Item.dbc"
$outputDisplayDbc = Join-Path $sourceDir "ItemDisplayInfo.dbc"
$outputMpq = Join-Path $buildDir "patch-Transmorph.MPQ"

New-Item -ItemType Directory -Force -Path $sourceDir | Out-Null
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
[IO.File]::WriteAllBytes($outputItemDbc, $itemBytes)
[IO.File]::WriteAllBytes($outputDisplayDbc, $displayBytes)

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
  ItemDbc = $outputItemDbc
  ItemDisplayInfoDbc = $outputDisplayDbc
  Applied = $applied
  Skipped = $skipped
}
