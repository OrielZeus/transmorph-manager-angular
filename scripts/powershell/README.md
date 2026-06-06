# PowerShell Scripts

These scripts are the only layer that modifies WoW patch files.

Main entrypoint:

```powershell
.\Update-Transmorph.ps1
```

Supported actions:

- `build`
- `install`
- `update`
- `rollback`
- `disable`
- `cleanup`
- `status`

The Angular UI calls the local Node API, and the API calls this entrypoint.
