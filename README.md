# Obsidian Tools for Windows

[![PowerShell Syntax Check](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml/badge.svg)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml)

Lightweight, zero-dependency PowerShell scripts for local-first Obsidian vaults and everyday Windows automation — no admin rights, plugins, or heavy frameworks required.

## Tools

| Tool | What It Does |
| :--- | :--- |
| [`markitdown-explorer/`](markitdown-explorer/) | Adds a Windows Explorer right-click menu to convert `.pdf`, `.docx`, `.pptx`, and `.xlsx` files into clean Markdown using [MarkItDown](https://github.com/microsoft/markitdown). |
| [`obsidian-github-sync/`](obsidian-github-sync/) | Hourly GitHub backup script and Windows Task Scheduler installer with clean-tree `git pull --ff-only` and filename-tagged commits. |
| [`vault-health-check/`](vault-health-check/) | Zero-token PowerShell health check for index line limits, `.obsidian/**/*.json` syntax, scheduled tasks, backup ZIP age, required files, and Git sync status. |

## Quick Start

```powershell
git clone https://github.com/lilbordyyy/Obsidian-Tools-for-Windows.git
cd Obsidian-Tools-for-Windows
```

Each folder contains its own standalone scripts and `README.md` with install, usage, and uninstall commands.

## Requirements
- Windows 10 or 11 (Windows PowerShell 5.1+ or PowerShell 7+)
- Git (for `obsidian-github-sync` and Git checks in `vault-health-check`)
- [MarkItDown](https://github.com/microsoft/markitdown) CLI (for `markitdown-explorer`)

## License
[MIT](LICENSE)
