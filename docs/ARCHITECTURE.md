# Architecture

## Goal

Provide a maintainable local manager for WoW 3.3.5 visual patch workflows without HTA/ActiveX.

## Layers

### Angular UI

Located in `src/`.

Responsibilities:

- Display configuration and status.
- Edit CSV rows.
- Open the new replacement modal.
- Show logs from every operation.
- Call the local API.

The UI does not directly touch the filesystem because browsers should not have that level of local access.

### Local Node API

Located in `server/server.ts`.

Responsibilities:

- Normalize user paths such as `replacements/csv` to `replacements.csv`.
- Load/create/save CSVs.
- Create CSV backups.
- List known CSV files.
- Execute PowerShell actions.
- Return command output to the UI log.

### PowerShell Scripts

Located in `scripts/powershell/`.

Responsibilities:

- Build modified DBC files.
- Create MPQ output under `runtime/mpq/build`.
- Install MPQ and addon into the WoW folder.
- Move cache to a timestamped backup.
- Roll back previous installs.
- Disable/remove Transmorph files.
- Refuse sensitive operations while WoW is open.

## Runtime Data

Generated data is placed under `runtime/` and ignored by git.

Examples:

- `runtime/mpq/build/patch-Transmorph.MPQ`
- `runtime/install_state/manifest.json`
- `runtime/csv_backups/*.csv`

## Why Not HTA

The older HTA implementation used ActiveX and embedded script execution. That worked locally but caused Windows Defender false positives and brittle behavior. The Angular/Node split is clearer: browser UI for interaction, local server for trusted operations.
