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

Put this folder in a **permanent location** (for example `C:\Tools\Obsidian-Tools-for-Windows`) before running setup. Do not leave it in `Downloads`, because Explorer and Task Scheduler point directly to the scripts inside it.

1. Open [Releases](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/releases) and download **`Obsidian-Tools-for-Windows-vX.Y.Z.zip`** under **Assets** (not `Source code (zip)`).
2. *(Recommended for unsigned downloads)* Right-click the `.zip` -> **Properties** -> check **Unblock** -> **OK**.
3. Right-click the `.zip` -> **Extract All...** into `C:\Tools` (do not run files from inside the `.zip` preview). This creates `C:\Tools\Obsidian-Tools-for-Windows`.
4. Open that folder and double-click **`Start-Setup.cmd`** to open the install/uninstall menu (no terminal needed).
   - If Windows SmartScreen shows **"Windows protected your PC"**, click **More info** -> **Run anyway**.

Or, if you prefer Git/PowerShell:

```powershell
git clone https://github.com/lilbordyyy/Obsidian-Tools-for-Windows.git
cd Obsidian-Tools-for-Windows
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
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

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

Built and tested with help from Google Antigravity.

## License
[MIT](LICENSE)
