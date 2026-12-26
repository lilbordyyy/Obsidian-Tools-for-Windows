<div align="center">

# Obsidian Tools for Windows

<p><strong>Right-click Markdown conversion, hourly GitHub backups, and vault checks — no admin rights.</strong></p>

[![CI](https://img.shields.io/github/actions/workflow/status/lilbordyyy/Obsidian-Tools-for-Windows/ps-syntax.yml?branch=main&style=flat-square&label=CI&labelColor=0D1117&color=161B22)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/actions/workflows/ps-syntax.yml)
[![Release](https://img.shields.io/github/v/release/lilbordyyy/Obsidian-Tools-for-Windows?style=flat-square&label=Release&labelColor=0D1117&color=161B22)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/releases)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-161B22?style=flat-square&labelColor=0D1117)](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows#quick-start)
[![License](https://img.shields.io/badge/License-MIT-161B22?style=flat-square&labelColor=0D1117)](LICENSE)

<p><a href="#quick-start">Quick Start</a> · <a href="#guides">Guides</a> · <a href="https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/releases">Releases</a></p>

<img src="docs/hero-preview.svg" width="860" alt="Obsidian Tools for Windows menu and vault health check output">

</div>

## Highlights

- **Zero Admin Rights:** User-scoped PowerShell scripts tested on both Windows PowerShell 5.1 and PowerShell 7+.
- **Double-Click Setup:** Open `Start-Setup.cmd` for a clean install, uninstall, and run menu — no terminal required.
- **3 Focused Tools:** File Explorer [MarkItDown](https://github.com/microsoft/markitdown) conversion, hourly Task Scheduler GitHub sync, and fast vault health audits.
- **No Extra Obsidian Plugins:** Runs outside Obsidian so your vault stays lean.

## Quick Start

Extract this folder into a **permanent location** (for example `C:\Tools\Obsidian-Tools-for-Windows`) before running setup. Do not leave it in `Downloads`, because Explorer and Task Scheduler point directly to the scripts inside it.

1. Open [Releases](https://github.com/lilbordyyy/Obsidian-Tools-for-Windows/releases) and download **`Obsidian-Tools-for-Windows-vX.Y.Z.zip`** under **Assets** (not `Source code (zip)`).
2. *(Recommended for unsigned downloads)* Right-click the `.zip` -> **Properties** -> check **Unblock** -> **OK**.
3. Right-click the `.zip` -> **Extract All...** into `C:\Tools` (creates `C:\Tools\Obsidian-Tools-for-Windows`).
4. Double-click **`Start-Setup.cmd`** to open the menu. If SmartScreen shows **"Windows protected your PC"**, click **More info** -> **Run anyway**.

## What's Inside

| Tool | What it does |
| :--- | :--- |
| [`Start-Setup.cmd`](Start-Setup.cmd) / [`setup.ps1`](setup.ps1) | Double-click launcher and simple menu to install, remove, or run any script below. |
| [`markitdown-explorer/`](markitdown-explorer/) | Adds a right-click option in File Explorer to convert `.pdf`, `.docx`, `.pptx`, and `.xlsx` files to Markdown using [MarkItDown](https://github.com/microsoft/markitdown). |
| [`obsidian-github-sync/`](obsidian-github-sync/) | Backs up your vault to GitHub every hour with Task Scheduler. Skips empty commits, pulls when clean, and lists changed filenames in the commit message. |
| [`vault-health-check/`](vault-health-check/) | Checks `.obsidian` JSON files, broken `[[wikilinks]]`, orphan notes, large files, and Git status. |

Each folder also has its own `README.md` if you want to run a script directly.

## Guides

<details>
<summary><strong>Git / PowerShell Setup & Sample Output</strong></summary>

```powershell
git clone https://github.com/lilbordyyy/Obsidian-Tools-for-Windows.git
cd Obsidian-Tools-for-Windows
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
```

Sample output (`vault-health-check`):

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

</details>

<details>
<summary><strong>Requirements & Automated Tests</strong></summary>

- Windows 10 or 11 (PowerShell 5.1+ or 7+)
- Git (only for `obsidian-github-sync` and Git checks)
- `winget` (only if you want `markitdown-explorer` to auto-install `uv`)
- [MarkItDown](https://github.com/microsoft/markitdown) (the installer can grab `uv` and `markitdown[pdf,docx,pptx,xlsx]` for you if missing)

Run the automated test suite locally (runs on both PowerShell 5.1 and 7+ in CI):

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

</details>

---

<div align="center">

**Built by [lilbordyyy](https://github.com/lilbordyyy)** · [Contributing](CONTRIBUTING.md) · [MIT License](LICENSE) · [Support via Finance HQ](https://lilbordyyy.github.io/Finance-HQ/)

<sub>Built and tested with help from Google Antigravity.</sub>

</div>
