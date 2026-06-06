# Transmorph Manager Angular

Angular + TypeScript desktop-local manager for WoW 3.3.5 visual replacement patches.

This project replaces the older HTA/ActiveX manager with a safer local web UI and a small Node backend. The UI edits CSV replacement rules; the backend reads/writes files and invokes the PowerShell build/install scripts.

## What It Does

- Edits visual replacement rows in `data/replacements.csv`.
- Creates a CSV if the configured path does not exist.
- Saves CSV changes with timestamped backups under `runtime/csv_backups`.
- Builds a visual MPQ using `Item.dbc` and `ItemDisplayInfo.dbc`.
- Installs, updates, disables, rolls back, cleans duplicates, and clears WoW cache through explicit PowerShell scripts.
- Blocks destructive operations when `Wow.exe` is running.

## Tech Stack

- **Angular 22**: UI, forms, table editing, modal workflow, action panel.
- **TypeScript**: strict app and backend code.
- **Tailwind CSS 4**: utility styling baseline.
- **Component CSS fallback**: permanent readable layout even if Tailwind generation changes.
- **Node + Express**: local API for filesystem access and PowerShell execution.
- **PowerShell**: DBC/MPQ build, install, rollback, cleanup, cache handling.

## Requirements

- Windows
- Node.js 24+ and npm 11+
- PowerShell
- WoW 3.3.5 client folder with `Wow.exe`
- MPQEditor and base DBC files, normally under:

```powershell
E:\Firestorm\WoW_335a_esES_patch_builder\MPQEditor.exe
E:\Firestorm\WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\Item.dbc
E:\Firestorm\WoW_335a_esES_patch_builder\PatchSource\DBFilesClient\ItemDisplayInfo.dbc
```

The scripts also tolerate the older `D:\Firestorm\...` defaults when those files exist.

## Run Locally

```powershell
cd E:\Firestorm\Transmorph\transmorph-manager-angular
npm install
npm start
```

Open:

```text
http://127.0.0.1:4200
```

The API runs on:

```text
http://127.0.0.1:4317
```

## Build

```powershell
npm run build
```

## Manual PowerShell Use

Build only:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\powershell\Update-Transmorph.ps1 `
  -Action build `
  -WowPath "E:\Firestorm\Ultimate WotLK Warmanes" `
  -ProjectRoot "E:\Firestorm\Transmorph\transmorph-manager-angular" `
  -ReplacementsCsv "E:\Firestorm\Transmorph\transmorph-manager-angular\data\replacements.csv"
```

Apply changes and clear cache:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\powershell\Update-Transmorph.ps1 `
  -Action update `
  -WowPath "E:\Firestorm\Ultimate WotLK Warmanes" `
  -ProjectRoot "E:\Firestorm\Transmorph\transmorph-manager-angular" `
  -ReplacementsCsv "E:\Firestorm\Transmorph\transmorph-manager-angular\data\replacements.csv" `
  -ClearCache
```

WoW must be closed before install, update, rollback, disable, or cache operations.

## Espanol

Este proyecto reemplaza el manager HTA anterior por una app local Angular + TypeScript con backend Node. La interfaz edita el CSV; el backend se encarga de leer/escribir archivos y ejecutar PowerShell de forma visible en el log.

### Como levantar

```powershell
cd E:\Firestorm\Transmorph\transmorph-manager-angular
npm install
npm start
```

Luego abrir:

```text
http://127.0.0.1:4200
```

### Flujo recomendado

1. Revisar `Carpeta WoW`.
2. Seleccionar o crear CSV.
3. Agregar reemplazos desde el modal.
4. Guardar CSV.
5. Construir MPQ.
6. Cerrar WoW.
7. Aplicar cambios.

### Seguridad

El proyecto evita HTA/ActiveX para reducir falsos positivos de Windows Defender. Las acciones siguen usando PowerShell porque modifican archivos locales y MPQ; por eso los comandos son explícitos, están en `scripts/powershell`, y se registran en el log de la aplicación.

## Repository Layout

```text
.
├── addon/                 # TransmorphLite WoW addon
├── data/                  # CSV replacement files and examples
├── docs/                  # Architecture, manual operations, security, roadmap
├── public/                # Angular public assets
├── scripts/powershell/    # Build/install/rollback/cleanup scripts
├── server/                # Local Express API
├── src/                   # Angular application
└── runtime/               # Generated locally, ignored by git
```

## Next Steps

- Weapon/item preview panel using Wowhead links or cached metadata.
- Safer CSV validation per row before build.
- Patch inspection/decompile workflow for older generated MPQs.
- UI presets for common 3.3.5 weapon classes and slots.
- Signed packaged desktop launcher if we want a one-click app later.
