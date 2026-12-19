# Vault Health Check

Zero-token PowerShell health check for a local-first Obsidian + Git vault.

## Checks
- Index file line count (`<50` by default)
- `.obsidian/**/*.json` syntax validity
- Optional Windows Task Scheduler task states
- Optional latest backup ZIP age (`<=36h`)
- Optional required files (e.g., `AGENTS.md`, `.antigravityignore`, shims)
- Git branch, uncommitted changes, and `ahead/behind` against `origin/main`

## Usage
```powershell
powershell -ExecutionPolicy Bypass -File ".\Test-VaultHealth.ps1" `
  -VaultPath "C:\Path\To\Vault" `
  -BackupDir "C:\Path\To\Backups" `
  -TaskNames @("MyDailyBackup", "MyVaultGitSync") `
  -RequiredFiles @("AGENTS.md", ".antigravityignore")
```
