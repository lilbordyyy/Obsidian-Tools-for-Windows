$ErrorActionPreference = 'Stop'

function Invoke-Safe {
    param([scriptblock]$Action)
    try {
        & $Action
    } catch {
        Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Read-CleanPath {
    param([string]$Prompt)
    $raw = Read-Host $Prompt
    if ($null -eq $raw) { return '' }
    $cleaned = $raw.Trim().Trim('"', "'")
    if ($cleaned -match '^[A-Za-z]:[/\\]?$') {
        return ($cleaned.Substring(0, 2) + '\')
    }
    return $cleaned.TrimEnd('\', '/')
}

while ($true) {
    Write-Host ''
    Write-Host '=== Obsidian Tools for Windows ==='
    Write-Host '1. Install MarkItDown Explorer right-click menu'
    Write-Host '2. Uninstall MarkItDown Explorer right-click menu'
    Write-Host '3. Install Hourly Obsidian GitHub Sync task'
    Write-Host '4. Uninstall Hourly Obsidian GitHub Sync task'
    Write-Host '5. Run Vault Health Check'
    Write-Host '0. Exit'
    $choice = Read-Host 'Select an option (0-5)'
    if ($null -eq $choice) {
        Write-Host 'Goodbye.'
        return
    }

    switch ($choice.Trim()) {
        '1' {
            Invoke-Safe {
                & (Join-Path $PSScriptRoot 'markitdown-explorer\install-context-menu.ps1')
            }
        }
        '2' {
            Invoke-Safe {
                & (Join-Path $PSScriptRoot 'markitdown-explorer\uninstall-context-menu.ps1')
            }
        }
        '3' {
            Invoke-Safe {
                $vaultPath = Read-CleanPath 'Enter full path to your Git-initialized Obsidian vault'
                if (-not $vaultPath) { throw 'Vault path cannot be empty.' }
                $taskNameRaw = Read-Host 'Task name (press Enter for ObsidianVaultGitSync)'
                $taskName = if ($taskNameRaw -and $taskNameRaw.Trim()) { $taskNameRaw.Trim() } else { 'ObsidianVaultGitSync' }
                $intervalRaw = Read-Host 'Sync interval in hours (1-168, press Enter for 1)'
                $interval = 1
                if ($intervalRaw -and $intervalRaw.Trim()) {
                    if (-not [int]::TryParse($intervalRaw.Trim(), [ref]$interval) -or $interval -lt 1 -or $interval -gt 168) {
                        throw 'Interval must be a whole number between 1 and 168.'
                    }
                }
                $branchRaw = Read-Host 'Git branch (press Enter for main)'
                $branch = if ($branchRaw -and $branchRaw.Trim()) { $branchRaw.Trim() } else { 'main' }
                $remoteRaw = Read-Host 'Git remote (press Enter for origin)'
                $remote = if ($remoteRaw -and $remoteRaw.Trim()) { $remoteRaw.Trim() } else { 'origin' }
                $hideRaw = Read-Host 'Hide note filenames from commit messages? (Y/n)'
                $noFilenames = -not ($hideRaw -match '^[Nn]')
                & (Join-Path $PSScriptRoot 'obsidian-github-sync\install-hourly-task.ps1') -VaultPath $vaultPath -TaskName $taskName -IntervalHours $interval -Branch $branch -Remote $remote -NoFilenames:$noFilenames
            }
        }
        '4' {
            Invoke-Safe {
                $taskNameRaw = Read-Host 'Task name to remove (press Enter for ObsidianVaultGitSync)'
                $taskName = if ($taskNameRaw -and $taskNameRaw.Trim()) { $taskNameRaw.Trim() } else { 'ObsidianVaultGitSync' }
                & (Join-Path $PSScriptRoot 'obsidian-github-sync\uninstall-hourly-task.ps1') -TaskName $taskName
            }
        }
        '5' {
            Invoke-Safe {
                $vaultPath = Read-CleanPath 'Enter full path to your Obsidian vault'
                if (-not $vaultPath) { throw 'Vault path cannot be empty.' }
                & (Join-Path $PSScriptRoot 'vault-health-check\Test-VaultHealth.ps1') -VaultPath $vaultPath
            }
        }
        '0' {
            Write-Host 'Goodbye.'
            return
        }
        default {
            Write-Host 'Invalid choice. Enter 0-5.' -ForegroundColor Yellow
        }
    }
}
