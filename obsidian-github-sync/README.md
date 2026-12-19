# Obsidian GitHub Hourly Sync

PowerShell script and Task Scheduler setup to back up a local Obsidian vault to GitHub every hour.

## What It Does
- Commits only when files change (no empty commits)
- Tags commits with up to 4 changed filenames (or pass `-NoFilenames` to hide note titles)
- Pulls cleanly (`--ff-only`) when local edits are clean
- Skips syncing if a detached `HEAD`, merge, rebase, or `.git/index.lock` is active
- Pushes queued offline commits on the next online run
- Writes logs to `%LOCALAPPDATA%\ObsidianVaultGitSync\sync.log`

## Before You Start (First-Time Setup)
Follow this exact order so the first sync does not fail or leak plugin tokens:

1. Install [Git for Windows](https://git-scm.com/download/win).
2. Create an **empty, Private** GitHub repository (do **not** initialize it with a README or license).
3. Set your Git identity once (use your GitHub noreply email to keep your real email private):
   ```powershell
   git config --global user.name "Your Name"
   git config --global user.email "your-id+username@users.noreply.github.com"
   ```
4. Create `.gitignore` inside your vault **before** running any sync (check community plugin `data.json` files because some store API keys or tokens):
   ```gitignore
   .obsidian/workspace.json
   .obsidian/workspace-mobile.json
   .obsidian/plugins/*/data.json
   .trash/
   .env
   .env.*
   *.pem
   *.key
   .DS_Store
   Thumbs.db
   desktop.ini
   ```
5. Initialize Git inside your vault and connect it to your empty private repo:
   ```powershell
   cd "C:\path\to\YourVault"
   git init -b main
   git remote add origin https://github.com/YOUR_USER/YOUR_PRIVATE_REPO.git
   ```
6. Run `sync-vault-github.ps1` **manually once** so GitHub authentication completes and your first push succeeds before registering the hidden scheduled task.

## Run Manually
```powershell
cd obsidian-github-sync
powershell -ExecutionPolicy Bypass -File .\sync-vault-github.ps1 -VaultPath "C:\path\to\YourVault"
```

## Install Hourly Scheduled Task
Requires Windows 10 or 11. Run from inside `obsidian-github-sync\`:
```powershell
cd obsidian-github-sync
powershell -ExecutionPolicy Bypass -File .\install-hourly-task.ps1 -VaultPath "C:\path\to\YourVault" -TaskName "ObsidianVaultGitSync" -IntervalHours 1
```
Optional flags: `-Branch main`, `-Remote origin`, `-NoFilenames`.

> Do not move or delete this folder after installing, since Task Scheduler points directly to `sync-vault-github.ps1`.

## Uninstall
```powershell
cd obsidian-github-sync
powershell -ExecutionPolicy Bypass -File .\uninstall-hourly-task.ps1 -TaskName "ObsidianVaultGitSync"
```
