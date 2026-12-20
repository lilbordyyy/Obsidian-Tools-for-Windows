# Obsidian Tools for Windows

[![PowerShell Syntax & Tests](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml/badge.svg)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml)

A small set of PowerShell scripts I use to manage Obsidian on Windows without admin rights or extra plugins.

## What's Inside

| Tool | What it does |
| :--- | :--- |
| [`Start-Setup.cmd`](Start-Setup.cmd) / [`setup.ps1`](setup.ps1) | Double-click launcher and simple menu to install, remove, or run any script below. |
| [`markitdown-explorer/`](markitdown-explorer/) | Adds a right-click option in File Explorer to convert `.pdf`, `.docx`, `.pptx`, and `.xlsx` files to Markdown using [MarkItDown](https://github.com/microsoft/markitdown). |
| [`obsidian-github-sync/`](obsidian-github-sync/) | Backs up your vault to GitHub every hour with Task Scheduler. Skips empty commits, pulls when clean, and lists changed filenames in the commit message. |
| [`vault-health-check/`](vault-health-check/) | Checks `.obsidian` JSON files, broken `[[wikilinks]]`, orphan notes, large files, and Git status. |

## Quick Start

Put this repo in a **permanent folder** (for example `C:\Tools\Obsidian-Tools-for-Windows`) before running setup, because Explorer and Task Scheduler point directly to the scripts inside it.

1. Download the `.zip` from [Releases](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/releases) and extract it to a permanent folder.
2. Double-click **`Start-Setup.cmd`** to open the install/uninstall menu (no terminal needed).

Or, if you prefer Git/PowerShell:

```powershell
git clone https://github.com/lilbordyyy/Obsidian-Tools-for-Windows.git
cd Obsidian-Tools-for-Windows
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

Each folder also has its own `README.md` if you want to run a script directly.

## Sample Output (`vault-health-check`)

```text
> powershell -ExecutionPolicy Bypass -File .\vault-health-check\Test-VaultHealth.ps1 -VaultPath "C:\Users\You\MyVault"
=== Vault Health Check (20-12-2026 01:02) ===
[PASS] Obsidian JSONs valid: 1/1
[WARN] Broken wikilinks: 1 (Home.md -> [[Missing Note]])
[INFO] Orphan notes: 1 (Notes/Orphan.md)
[PASS] Large files (>10 MB): 0
[INFO] Git: not a Git repository
=== OVERALL: PASS (0 fails, 1 warning(s)) ===
```

## Tests

Run the automated test suite locally (runs on both PowerShell 5.1 and 7+ in CI):

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

## Needs
- Windows 10 or 11 (PowerShell 5.1+ or 7+)
- Git (only for `obsidian-github-sync` and Git checks)
- `winget` (only if you want `markitdown-explorer` to auto-install `uv`)
- [MarkItDown](https://github.com/microsoft/markitdown) (the installer can grab `uv` and `markitdown[pdf,docx,pptx,xlsx]` for you if missing)

## License
[MIT](LICENSE)
