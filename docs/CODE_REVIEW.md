# Code Review Notes

## What Was Improved

- Replaced fragile HTA/ActiveX UI with Angular.
- Moved filesystem and PowerShell execution into a local Node API.
- Added visible logs for each user action.
- Added CSV path normalization.
- Added CSV create/load/save endpoints.
- Added backups before CSV overwrite.
- Added WoW process guard before sensitive operations.
- Added runtime folder for generated artifacts.

## Current Validation Rules

- CSV path is normalized and `/csv` is corrected to `.csv`.
- Missing CSV can be created from the UI.
- Save creates parent folders.
- PowerShell refuses sensitive operations while WoW is running.
- Build fails fast when DBC/MPQEditor dependencies are missing.

## Known Gaps

- Row-level validation is basic.
- No item preview yet.
- No automated MPQ diff/decompile workflow yet.
- No packaged desktop launcher yet.

## Recommended Next Review

Focus on:

- CSV schema validation.
- More precise slot/inventory/sheath rules.
- Safer handling of duplicate patches.
- User-facing confirmation before rollback/disable.
