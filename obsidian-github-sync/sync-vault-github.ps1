param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$Branch = 'main',
    [string]$Remote = 'origin',
    [switch]$NoFilenames,
    [string]$LogPath = (Join-Path $env:LOCALAPPDATA 'ObsidianVaultGitSync\sync.log')
)

$ErrorActionPreference = 'Stop'

function Write-SyncLog {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'dd-MM-yyyy HH:mm:ss')] $Message"
    Write-Output $line
    if ($LogPath) {
        try {
            $logDir = Split-Path -Path $LogPath -Parent
            if ($logDir -and -not (Test-Path -LiteralPath $logDir)) {
                New-Item -ItemType Directory -Force -Path $logDir | Out-Null
            }
            if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
                $info = Get-Item -LiteralPath $LogPath
                if ($info.Length -gt 1MB) {
                    $tail = @(Get-Content -LiteralPath $LogPath -Tail 500 -Encoding UTF8)
                    [System.IO.File]::WriteAllLines($LogPath, [string[]]$tail, (New-Object System.Text.UTF8Encoding($false)))
                }
            }
            Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
        } catch {
            # Do not fail sync if logging cannot write
        }
    }
}

function Find-Git {
    $candidates = @(
        'C:\Program Files\Git\cmd\git.exe',
        'C:\Program Files (x86)\Git\cmd\git.exe',
        (Join-Path $env:LOCALAPPDATA 'Programs\Git\cmd\git.exe')
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    $cmd = Get-Command git -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw 'Git not found. Install Git for Windows from https://git-scm.com/download/win'
}

function Invoke-GitCapture {
    param([string]$GitExe, [string[]]$GitArgs)
    $prevErr = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $GitExe @GitArgs 2>&1
        return [PSCustomObject]@{
            ExitCode = $LASTEXITCODE
            Output   = $output
        }
    } finally {
        $ErrorActionPreference = $prevErr
    }
}

$git = Find-Git

$cleanVault = $VaultPath.Trim().Trim('"')
if ($cleanVault -notmatch '^[A-Za-z]:\\$') { $cleanVault = $cleanVault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath $cleanVault -PathType Container)) {
    Write-SyncLog "ERROR: Vault folder not found: $cleanVault"
    throw "Vault folder not found: $cleanVault"
}

$resolvedVault = (Resolve-Path -LiteralPath $cleanVault).ProviderPath
if ($resolvedVault -notmatch '^[A-Za-z]:\\$') { $resolvedVault = $resolvedVault.TrimEnd('\', '/') }
$gitDir = Join-Path $resolvedVault '.git'
if (-not (Test-Path -LiteralPath $gitDir)) {
    Write-SyncLog "ERROR: Git repository not found at: $resolvedVault"
    throw "Git repository not found at: $resolvedVault"
}

# Abort safely if a merge, rebase, or lock file is active
foreach ($stateFile in @('MERGE_HEAD', 'REBASE_HEAD', 'rebase-merge', 'rebase-apply', 'CHERRY_PICK_HEAD', 'index.lock')) {
    if (Test-Path -LiteralPath (Join-Path $gitDir $stateFile)) {
        Write-SyncLog "SKIP: Active Git state ($stateFile) detected. Resolve it manually before syncing."
        return
    }
}

$env:GIT_TERMINAL_PROMPT = '0'
$prevEncoding = $null
try {
    $prevEncoding = [Console]::OutputEncoding
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {
    # Headless/redirected hosts may not expose a console handle
}

Push-Location -LiteralPath $resolvedVault
try {
    $symRes = Invoke-GitCapture -GitExe $git -GitArgs @('symbolic-ref', '-q', 'HEAD')
    if ($symRes.ExitCode -ne 0) {
        Write-SyncLog 'SKIP: Detached HEAD detected. Check out a branch before syncing.'
        return
    }

    $statusRes = Invoke-GitCapture -GitExe $git -GitArgs @('status', '--porcelain')
    if ($statusRes.ExitCode -ne 0) {
        $msg = ($statusRes.Output | Out-String).Trim()
        Write-SyncLog "ERROR: git status failed: $msg"
        throw "git status failed with exit code $($statusRes.ExitCode)"
    }

    $statusLines = @($statusRes.Output | Where-Object { $null -ne $_ -and $_.ToString().Trim().Length -gt 0 })
    $curBranchRes = Invoke-GitCapture -GitExe $git -GitArgs @('branch', '--show-current')
    $activeBranch = if ($curBranchRes.ExitCode -eq 0 -and $curBranchRes.Output) {
        ($curBranchRes.Output | Out-String).Trim()
    } else {
        $Branch
    }
    if ($activeBranch -and $activeBranch -ne $Branch) {
        Write-SyncLog "WARN: Active branch is '$activeBranch' (expected '$Branch'). Using '$activeBranch'."
        $Branch = $activeBranch
    }

    # Pull remote updates only when the working tree is clean and HEAD exists
    $headRes = Invoke-GitCapture -GitExe $git -GitArgs @('rev-parse', 'HEAD')
    $hasHead = ($headRes.ExitCode -eq 0)
    if ($statusLines.Count -eq 0 -and $hasHead) {
        $beforeHead = ($headRes.Output | Out-String).Trim()
        $pullRes = Invoke-GitCapture -GitExe $git -GitArgs @('pull', '--ff-only', $Remote, $Branch, '--quiet')
        if ($pullRes.ExitCode -eq 0) {
            $afterRes = Invoke-GitCapture -GitExe $git -GitArgs @('rev-parse', 'HEAD')
            $afterHead = if ($afterRes.ExitCode -eq 0) { ($afterRes.Output | Out-String).Trim() } else { '' }
            if ($beforeHead -and $afterHead -and ($beforeHead -ne $afterHead)) {
                Write-SyncLog "Pulled remote updates ($($beforeHead.Substring(0,7)) -> $($afterHead.Substring(0,7)))."
            }
        } else {
            $pullDetail = ($pullRes.Output | ForEach-Object { $_.ToString() } | Out-String).Trim()
            if ($pullDetail -match 'Not possible to fast-forward|divergent') {
                Write-SyncLog "WARN: Fast-forward pull skipped (local and remote diverged). Resolve manually before pushing."
            } elseif ($pullDetail -match 'Authentication failed|Permission denied|could not read Username') {
                Write-SyncLog "WARN: Fast-forward pull skipped (authentication failed). Re-authenticate Git credentials."
            } elseif ($pullDetail -match "couldn't find remote ref|does not appear to be a git repository") {
                Write-SyncLog "WARN: Fast-forward pull skipped (remote branch '$Remote/$Branch' not found yet)."
            } else {
                Write-SyncLog "Skipped fast-forward pull (offline or unreachable); continuing."
            }
        }
    }

    if (-not (Test-Path -LiteralPath (Join-Path $resolvedVault '.gitignore') -PathType Leaf)) {
        Write-SyncLog 'WARN: No .gitignore found in vault. Add one to avoid pushing plugin data.json, .env, or .trash/.'
    }

    $addRes = Invoke-GitCapture -GitExe $git -GitArgs @('add', '-A')
    if ($addRes.ExitCode -ne 0) {
        $msg = ($addRes.Output | Out-String).Trim()
        Write-SyncLog "ERROR: git add -A failed: $msg"
        throw "git add -A failed with exit code $($addRes.ExitCode)"
    }

    $diffRes = Invoke-GitCapture -GitExe $git -GitArgs @('-c', 'core.quotepath=false', 'diff', '--cached', '--name-only')
    $changed = @()
    if ($diffRes.ExitCode -eq 0) {
        $changed = @($diffRes.Output | Where-Object { $_ -and $_.ToString().Trim() } | ForEach-Object { $_.ToString().Trim() })
    }

    foreach ($relChanged in $changed) {
        $fullChanged = Join-Path $resolvedVault $relChanged
        if (Test-Path -LiteralPath $fullChanged -PathType Leaf) {
            $lenMB = (Get-Item -LiteralPath $fullChanged).Length / 1MB
            if ($lenMB -gt 50) {
                Write-SyncLog "WARN: Large staged file ($relChanged, $([math]::Round($lenMB, 1)) MB) may be rejected by GitHub."
            }
        }
    }

    $stamp = Get-Date -Format 'dd-MM-yyyy HH:mm'
    if ($changed.Count -gt 0) {
        if ($NoFilenames) {
            $commitMsg = "Vault sync $stamp ($($changed.Count) file(s))"
        } else {
            $names = @($changed | ForEach-Object { Split-Path $_ -Leaf } | Select-Object -Unique)
            $shown = $names | Select-Object -First 4
            $summary = $shown -join ', '
            if ($names.Count -gt 4) {
                $summary += ", +$($names.Count - 4) more"
            }
            $commitMsg = "Vault sync $stamp - $summary"
        }

        $commitRes = Invoke-GitCapture -GitExe $git -GitArgs @('commit', '-m', $commitMsg)
        if ($commitRes.ExitCode -ne 0) {
            $msg = ($commitRes.Output | Out-String).Trim()
            Write-SyncLog "ERROR: git commit failed: $msg"
            throw "git commit failed with exit code $($commitRes.ExitCode)"
        }
    }

    $aheadRes = Invoke-GitCapture -GitExe $git -GitArgs @('rev-list', '--count', '@{u}..HEAD')
    $ahead = if ($aheadRes.ExitCode -eq 0 -and ($aheadRes.Output | Out-String).Trim() -match '^\d+$') {
        [int](($aheadRes.Output | Out-String).Trim())
    } elseif ($changed.Count -gt 0) {
        1
    } else {
        # Check if HEAD exists and has no upstream yet
        $hasHeadNow = (Invoke-GitCapture -GitExe $git -GitArgs @('rev-parse', 'HEAD')).ExitCode -eq 0
        if ($hasHeadNow -and $aheadRes.ExitCode -ne 0) { 1 } else { 0 }
    }

    if ($ahead -eq 0) {
        Write-SyncLog 'No vault changes to sync.'
        return
    }

    $pushRes = Invoke-GitCapture -GitExe $git -GitArgs @('push', '-u', $Remote, $Branch)
    if ($pushRes.ExitCode -ne 0) {
        $msg = ($pushRes.Output | Out-String).Trim()
        Write-SyncLog "ERROR: git push failed: $msg"
        throw "git push failed with exit code $($pushRes.ExitCode)"
    }
    Write-SyncLog "Synced vault to GitHub ($stamp, $ahead commit(s) pushed)."
} finally {
    Pop-Location
    if ($null -ne $prevEncoding) {
        try { [Console]::OutputEncoding = $prevEncoding } catch {}
    }
}
