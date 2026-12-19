# Vault Health Check

Quick PowerShell check for any local Obsidian vault. Runs locally with no plugins or APIs.

## Checks
- `.obsidian/**/*.json` syntax validity (UTF-8, including files over 2 MB on PowerShell 5.1)
- Broken `[[wikilinks]]` (includes non-Markdown attachments; ignores fenced code blocks, inline code, comments, and URLs)
- Orphan notes with no incoming links (informational; ignores self-links, root `README.md`, `index.md`, `Home.md`, and optional `-IndexFile`)
- Large files exceeding `-MaxFileSizeMB` (default `10` MB, excludes `.git/` and `.trash/`)
- Git branch, uncommitted changes, and `ahead / behind` against `origin/main` (if `.git` exists)
- **Optional:** `-IndexFile` line-count cap (`-MaxIndexLines`, default `50`), `-TaskNames` scheduled task states, `-BackupDir` latest backup ZIP age (`<=36h`), and `-RequiredFiles`

## Usage
Basic check (works on any Obsidian vault):
```powershell
cd vault-health-check
powershell -ExecutionPolicy Bypass -File ".\Test-VaultHealth.ps1" -VaultPath "C:\Users\You\MyVault"
```

Full check with optional array flags (use `-Command` so PowerShell parses `@(...)` arrays):
```powershell
cd vault-health-check
powershell -ExecutionPolicy Bypass -Command "& '.\Test-VaultHealth.ps1' -VaultPath 'C:\Users\You\MyVault' -MaxFileSizeMB 25 -IndexFile 'INDEX.md' -BackupDir 'C:\Users\You\Backups' -TaskNames @('MyDailyBackup','ObsidianVaultGitSync') -RequiredFiles @('README.md','.gitignore')"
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
