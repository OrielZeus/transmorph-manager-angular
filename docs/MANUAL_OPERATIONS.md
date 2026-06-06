# Manual Operations

This document explains what the UI does under the hood.

## Build MPQ

Runs:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\powershell\Update-Transmorph.ps1 `
  -Action build `
  -WowPath "E:\Firestorm\Ultimate WotLK Warmanes" `
  -ProjectRoot "<repo-root>" `
  -ReplacementsCsv "<repo-root>\data\replacements.csv"
```

Output:

```text
runtime\mpq\build\patch-Transmorph.MPQ
runtime\mpq\visual_source\DBFilesClient\Item.dbc
runtime\mpq\visual_source\DBFilesClient\ItemDisplayInfo.dbc
```

## Apply Changes

Runs `build`, then installs the generated MPQ and addon:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\powershell\Update-Transmorph.ps1 `
  -Action update `
  -WowPath "E:\Firestorm\Ultimate WotLK Warmanes" `
  -ProjectRoot "<repo-root>" `
  -ReplacementsCsv "<repo-root>\data\replacements.csv" `
  -ClearCache
```

The script refuses to run if WoW is open.

## Cleanup Duplicates

Moves duplicate active Transmorph MPQs into:

```text
runtime\install_state\legacy_patches
```

## Rollback

Uses:

```text
runtime\install_state\manifest.json
```

It restores the previous MPQ/addon backup if available.

## Disable

Moves current Transmorph addon/MPQ into:

```text
runtime\install_state\removed
```

## CSV Editing Without Manual File Edits

Use the UI:

1. Select CSV.
2. Click `Nuevo reemplazo`.
3. Fill IDs/names/slot.
4. Save CSV.
5. Build or apply.

The CSV remains human-readable for review, but manual editing is not required.
