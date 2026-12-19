# Vault Health Check

Zero-token PowerShell health check for any local Obsidian vault (with optional Git and backup checks).

## Checks
- `.obsidian/**/*.json` syntax validity
- Broken `[[wikilinks]]` (skips fenced code blocks, inline code, and URLs)
- Orphan notes with no incoming links (informational; ignores root `README.md`, `index.md`, `Home.md`, and optional `-IndexFile`)
- Large files exceeding `-MaxFileSizeMB` (default `10` MB, excludes `.git/`)
- Git branch, uncommitted changes, and `ahead/behind` against `origin/main` (if `.git` exists)
- **Optional:** `-IndexFile` line-count cap (`-MaxIndexLines`, default `50`), `-TaskNames` scheduled task states, `-BackupDir` latest backup ZIP age (`<=36h`), and `-RequiredFiles`

## Usage
Basic check (works on any Obsidian vault):
```powershell
powershell -ExecutionPolicy Bypass -File ".\Test-VaultHealth.ps1" -VaultPath "C:\Users\You\MyVault"
```

Full check with optional flags:
```powershell
powershell -ExecutionPolicy Bypass -File ".\Test-VaultHealth.ps1" `
  -VaultPath "C:\Users\You\MyVault" `
  -MaxFileSizeMB 25 `
  -IndexFile "memory-index.md" `
  -BackupDir "C:\Users\You\Backups" `
  -TaskNames @("MyDailyBackup", "ObsidianVaultGitSync") `
  -RequiredFiles @("AGENTS.md", ".antigravityignore")
```

Skip link or orphan scanning on very large vaults with `-SkipLinks` or `-SkipOrphans`.

## Example Output
```text
=== Vault Health Check (20-12-2026 01:02) ===
[PASS] Obsidian JSONs valid: 1/1
[WARN] Broken wikilinks: 1 (Home.md -> [[Missing Note]])
[INFO] Orphan notes: 1 (Notes/Orphan.md)
[PASS] Large files (>10 MB): 0
[INFO] Git: not a Git repository
=== OVERALL: PASS (0 fails, 1 warning(s)) ===
```
