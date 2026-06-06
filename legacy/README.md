# Legacy Version

The previous manager was HTA-based and used ActiveX to read files and invoke PowerShell.

It is intentionally not part of the new application path because that model was brittle and could trigger Windows Defender warnings. The new Angular + Node version replaces it.

If old files are needed for reference, keep them outside the shipped repository as local historical backup only.
