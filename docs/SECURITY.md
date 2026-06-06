# Security And Windows Defender Notes

## Design Choices

This version intentionally avoids:

- HTA execution.
- ActiveX browser APIs.
- Embedded one-off script strings in UI files.
- Shipping generated MPQ/DBC artifacts in git.

The only code allowed to modify local files is:

- `server/server.ts`
- scripts under `scripts/powershell/`

## PowerShell Scope

PowerShell is still required because the application modifies local WoW files and builds MPQ artifacts. The commands are explicit and visible in the UI log before results are shown.

## Safety Guards

- WoW-open checks before install/update/rollback/disable/cache operations.
- CSV backups before save.
- Runtime files are isolated under `runtime/`.
- Generated binaries are ignored by git.
- Build scripts validate required DBC and MPQEditor paths.

## Defender False Positives

The previous HTA/ActiveX approach could trigger false positives because it combined a browser shell, filesystem access, and command execution. The new implementation separates those concerns and should be easier to inspect.

If Defender flags anything, inspect:

1. The exact file path.
2. Whether it is generated runtime output.
3. Whether it came from the old HTA folder.
4. Whether PowerShell execution policy or unsigned scripts caused the warning.

Do not whitelist blindly. Review the script content first.
