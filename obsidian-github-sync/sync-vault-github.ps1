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
    $dirty = & $git status --porcelain
    if (-not $dirty) {
        & $git fetch $Remote $Branch 2>$null
        if ($LASTEXITCODE -eq 0) {
            & $git merge --ff-only "$Remote/$Branch" 2>$null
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
