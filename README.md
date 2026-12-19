# Obsidian Tools for Windows

[![PowerShell Syntax Check](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml/badge.svg)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml)

Lightweight, zero-dependency PowerShell scripts for local-first Obsidian vaults and everyday Windows automation — no admin rights, plugins, or heavy frameworks required.

## Tools

| Tool | What It Does |
| :--- | :--- |
| [`setup.ps1`](setup.ps1) | 1-command interactive menu to install, uninstall, or run any tool below. |
| [`markitdown-explorer/`](markitdown-explorer/) | Adds a Windows Explorer right-click menu to convert `.pdf`, `.docx`, `.pptx`, and `.xlsx` files into clean Markdown using [MarkItDown](https://github.com/microsoft/markitdown) (with optional auto-install). |
| [`obsidian-github-sync/`](obsidian-github-sync/) | Hourly GitHub backup script, Task Scheduler installer, and uninstaller with clean-tree `git pull --ff-only` and filename-tagged commits. |
| [`vault-health-check/`](vault-health-check/) | Zero-token PowerShell health check for `.obsidian/**/*.json` validity, broken `[[wikilinks]]`, orphan notes, large files, backup age, and Git sync status. |

## Quick Start

```powershell
git clone https://github.com/lilbordyyy/Obsidian-Tools-for-Windows.git
cd Obsidian-Tools-for-Windows
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

You can also run each tool's standalone scripts directly — see the `README.md` inside each folder.

## Example Output (`vault-health-check`)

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

## Requirements
- Windows 10 or 11 (Windows PowerShell 5.1+ or PowerShell 7+)
- Git (for `obsidian-github-sync` and Git checks in `vault-health-check`)
- [MarkItDown](https://github.com/microsoft/markitdown) CLI (auto-installed optionally by `markitdown-explorer\install-context-menu.ps1`)

## License
[MIT](LICENSE)
