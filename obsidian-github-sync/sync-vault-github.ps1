param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$Branch = 'main',
    [string]$Remote = 'origin'
)

$ErrorActionPreference = 'Stop'

$git = if (Test-Path 'C:\Program Files\Git\cmd\git.exe') { 'C:\Program Files\Git\cmd\git.exe' } else { 'git' }

if (-not (Test-Path (Join-Path $VaultPath '.git'))) {
    throw "Git repository not found at: $VaultPath"
}

Push-Location $VaultPath
try {
    # Pull remote updates only when the working tree is clean
    $status = @(& $git status --porcelain | Where-Object { $_ })
    if ($status.Count -eq 0) {
        $beforeHead = (& $git rev-parse HEAD 2>$null)
        $prevErr = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        & $git pull --ff-only $Remote $Branch --quiet 2>&1 | Out-Null
        $pullExit = $LASTEXITCODE
        $ErrorActionPreference = $prevErr
        if ($pullExit -eq 0) {
            $afterHead = (& $git rev-parse HEAD 2>$null)
            if ($beforeHead -and $afterHead -and ($beforeHead -ne $afterHead)) {
                Write-Output "Pulled remote vault updates ($($beforeHead.Substring(0,7)) -> $($afterHead.Substring(0,7)))."
            }
        } else {
            Write-Output "Skipped fast-forward pull (offline or diverged); continuing."
        }
    }

    & $git add -A
    $changed = @(& $git -c core.quotepath=false diff --cached --name-only | Where-Object { $_ })

    $stamp = Get-Date -Format 'dd-MM-yyyy HH:mm'
    if ($changed.Count -gt 0) {
        $names = @($changed | ForEach-Object { Split-Path $_ -Leaf } | Select-Object -Unique)
        $shown = $names | Select-Object -First 4
        $summary = $shown -join ', '
        if ($names.Count -gt 4) {
            $summary += ", +$($names.Count - 4) more"
        }

        & $git commit -m "Vault sync $stamp - $summary"
        if ($LASTEXITCODE -ne 0) { throw "git commit failed with exit code $LASTEXITCODE" }
    }

    $aheadRaw = & $git rev-list --count '@{u}..HEAD' 2>$null
    $ahead = if ($LASTEXITCODE -eq 0 -and $aheadRaw) {
        [int]$aheadRaw
    } elseif ($changed.Count -gt 0) {
        1
    } else {
        0
    }

    if ($ahead -eq 0) {
        Write-Output "No vault changes to sync."
        return
    }

    & $git push -u $Remote $Branch
    if ($LASTEXITCODE -ne 0) { throw "git push failed with exit code $LASTEXITCODE" }
    Write-Output "Synced vault to GitHub ($stamp, $ahead commit(s) pushed)."
}
finally {
    Pop-Location
}
