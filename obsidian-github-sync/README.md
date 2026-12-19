# Obsidian GitHub Hourly Sync

Lightweight PowerShell script and Windows Task Scheduler installer to back up any local Obsidian vault to GitHub every hour with filename-tagged commit messages.

## Features
- Commits only when files actually change (no empty commits)
- Tags commits with up to 4 changed filenames (`Vault sync DD-MM-YYYY HH:mm - note1.md, note2.md`)
- Pulls cleanly (`--ff-only`) when local edits are clean
- Auto-pushes queued offline commits on the next online run

## Recommended `.gitignore` for Your Vault
```gitignore
.obsidian/workspace.json
.obsidian/workspace-mobile.json
.trash/
.env
.env.*
*.pem
*.key
.DS_Store
Thumbs.db
desktop.ini
```

## Run Manually
```powershell
powershell -ExecutionPolicy Bypass -File .\sync-vault-github.ps1 -VaultPath "C:\path\to\YourVault"
```

## Install Hourly Scheduled Task
```powershell
powershell -ExecutionPolicy Bypass -File .\install-hourly-task.ps1 -VaultPath "C:\path\to\YourVault" -TaskName "ObsidianVaultGitSync" -IntervalHours 1
```

## Uninstall
```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall-hourly-task.ps1 -TaskName "ObsidianVaultGitSync"
```
