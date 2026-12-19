# MarkItDown Explorer Context Menu

Right-click any `.pdf`, `.docx`, `.pptx`, or `.xlsx` file in Windows Explorer and convert it to a Markdown file in the same folder. No admin rights needed.

If `<filename>.md` already exists, the script saves `<filename>-1.md` instead of overwriting your note. If conversion fails, a popup window shows the error.

## Prerequisites
- Windows 10 or 11
- [MarkItDown](https://github.com/microsoft/markitdown) CLI installed with PDF/Office extras on `PATH` or at `%USERPROFILE%\.local\bin\markitdown.exe`
  ```powershell
  uv tool install "markitdown[pdf,docx,pptx,xlsx]"
  ```

## Install
Run from inside `markitdown-explorer\` (registers keys under `HKCU:\Software\Classes\SystemFileAssociations\`):
```powershell
cd markitdown-explorer
powershell -ExecutionPolicy Bypass -File .\install-context-menu.ps1
```
If `markitdown` is not installed yet, the installer asks to install `uv` + `markitdown[pdf,docx,pptx,xlsx]` automatically. Pass `-AutoInstall` to skip the prompt:
```powershell
powershell -ExecutionPolicy Bypass -File .\install-context-menu.ps1 -AutoInstall
```

> Do not move or delete this folder after installing, since Explorer points directly to `convert-to-markdown.ps1`.

## Usage
1. On Windows 11, press **Shift + Right-click** (or **Right-click -> Show more options**) on a `.pdf`, `.docx`, `.pptx`, or `.xlsx` file.
2. Click **Convert to Markdown (MarkItDown)**.
3. `<filename>.md` is written next to the source file (`<filename>-1.md` if `<filename>.md` already exists).

## Uninstall
```powershell
cd markitdown-explorer
powershell -ExecutionPolicy Bypass -File .\uninstall-context-menu.ps1
```
