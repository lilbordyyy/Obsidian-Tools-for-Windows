# MarkItDown Explorer Context Menu

Right-click any `.pdf`, `.docx`, `.pptx`, or `.xlsx` file in Windows Explorer and convert it to clean Markdown beside the original file (no admin rights required).

## Prerequisites
- Windows 10 or 11
- [MarkItDown](https://github.com/microsoft/markitdown) CLI installed on `PATH` or at `%USERPROFILE%\.local\bin\markitdown.exe`
  ```powershell
  uv tool install markitdown
  ```

## Install
Run from PowerShell (registers keys under `HKCU:\Software\Classes\SystemFileAssociations\`):
```powershell
powershell -ExecutionPolicy Bypass -File .\install-context-menu.ps1
```
If `markitdown` is not installed yet, the installer asks to install `uv` + `markitdown` automatically. Pass `-AutoInstall` to skip the prompt:
```powershell
powershell -ExecutionPolicy Bypass -File .\install-context-menu.ps1 -AutoInstall
```

## Usage
1. On Windows 11, press **Shift + Right-click** (or **Right-click → Show more options**) on a `.pdf`, `.docx`, `.pptx`, or `.xlsx` file.
2. Click **Convert to Markdown (MarkItDown)**.
3. `<filename>.md` is written next to the source file.

## Uninstall
```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall-context-menu.ps1
```
