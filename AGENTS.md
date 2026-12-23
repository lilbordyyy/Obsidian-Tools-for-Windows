# AGENTS.md

Instructions for Google Jules and other automated coding agents working in this repo.

## Commands (run from repo root)
- **Run tests (PowerShell 7):** `pwsh -File ./tests/Run-Tests.ps1`
- **Run tests (Windows PowerShell 5.1):** `powershell -ExecutionPolicy Bypass -File ./tests/Run-Tests.ps1`
- **Syntax check:** Every `.ps1` file must parse with 0 errors under both PowerShell 7 and Windows PowerShell 5.1 (`[System.Management.Automation.Language.Parser]::ParseFile`).

## Repo Structure
- `markitdown-explorer/` — Explorer right-click MarkItDown converter and installers
- `obsidian-github-sync/` — hourly GitHub vault sync script and scheduled task installers
- `vault-health-check/` — read-only vault health checker
- `tests/Run-Tests.ps1` — automated test suite
- `setup.ps1`, `Start-Setup.cmd` — user-scoped interactive installer

## Guardrails
- Keep every `.ps1` script compatible with **both Windows PowerShell 5.1 and PowerShell 7** (no PS 7-only operators: `??`, `&&`, `||`, `?:`; pure ASCII files).
- Keep installs **user-scoped** (no admin rights required).
- Write READMEs and docs in short, plain sentences with no marketing buzzwords.
- Never commit personal names, local machine paths, secrets, or real vault names.

## Testing & PR Rules
- Keep each PR focused on one task.
- Add or update tests in `tests/Run-Tests.ps1` for any script behavior change.
- CI runs on `windows-latest` with both PowerShell 5.1 and PowerShell 7.
