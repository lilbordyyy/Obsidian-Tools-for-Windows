param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$BackupDir = '',
    [string]$IndexFile = '',
    [int]$MaxIndexLines = 50,
    [int]$MaxFileSizeMB = 10,
    [switch]$SkipLinks,
    [switch]$SkipOrphans,
    [string[]]$TaskNames = @(),
    [string[]]$RequiredFiles = @(),
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Continue'
$fails = 0
$warns = 0

if (-not (Test-Path $VaultPath -PathType Container)) {
    Write-Host "[FAIL] Vault path not found: $VaultPath"
    exit 1
}

$vaultRoot = (Resolve-Path $VaultPath).Path.TrimEnd('\', '/')
Write-Host "=== Vault Health Check ($(Get-Date -Format 'dd-MM-yyyy HH:mm')) ==="

# 1. Obsidian JSON validity
$obsidianDir = Join-Path $vaultRoot '.obsidian'
if (Test-Path $obsidianDir -PathType Container) {
    $jsonFiles = @(Get-ChildItem $obsidianDir -Recurse -Filter '*.json' -File -ErrorAction SilentlyContinue)
    $badJson = @()
    foreach ($jf in $jsonFiles) {
        try {
            Get-Content $jf.FullName -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | Out-Null
        } catch {
            $badJson += $jf.Name
        }
    }
    if ($badJson.Count -eq 0) {
        Write-Host "[PASS] Obsidian JSONs valid: $($jsonFiles.Count)/$($jsonFiles.Count)"
    } else {
        $fails++
        Write-Host "[FAIL] Invalid Obsidian JSONs: $($badJson -join ', ')"
    }
} else {
    Write-Host "[SKIP] No .obsidian folder found"
}

# Collect Markdown notes (excluding .obsidian, .trash, .git)
$mdFiles = @(Get-ChildItem $vaultRoot -Recurse -Filter '*.md' -File -ErrorAction SilentlyContinue | Where-Object {
    $rel = $_.FullName.Substring($vaultRoot.Length).TrimStart('\', '/')
    $rel -notmatch '^(\.obsidian|\.trash|\.git)(\\|/|$)'
})

# 2. Broken [[wikilinks]] & 3. Orphan notes
if (-not $SkipLinks -or -not $SkipOrphans) {
    $validTargets = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $incoming = @{}
    $noteMeta = @()

    foreach ($mf in $mdFiles) {
        $relPath = $mf.FullName.Substring($vaultRoot.Length).TrimStart('\', '/').Replace('\', '/')
        $relNoExt = if ($relPath.EndsWith('.md', [System.StringComparison]::OrdinalIgnoreCase)) {
            $relPath.Substring(0, $relPath.Length - 3)
        } else { $relPath }
        $base = $mf.Name
        $baseNoExt = $mf.BaseName

        [void]$validTargets.Add($relPath)
        [void]$validTargets.Add($relNoExt)
        [void]$validTargets.Add($base)
        [void]$validTargets.Add($baseNoExt)

        $incoming[$relNoExt.ToLowerInvariant()] = 0
        $noteMeta += [PSCustomObject]@{
            File      = $mf
            RelPath   = $relPath
            RelNoExt  = $relNoExt.ToLowerInvariant()
            BaseNoExt = $baseNoExt.ToLowerInvariant()
        }
    }

    # Map basename -> list of relNoExt keys for orphan incoming tracking
    $baseToKeys = @{}
    foreach ($n in $noteMeta) {
        if (-not $baseToKeys.ContainsKey($n.BaseNoExt)) {
            $baseToKeys[$n.BaseNoExt] = @()
        }
        $baseToKeys[$n.BaseNoExt] += $n.RelNoExt
    }

    $checkedLinks = 0
    $brokenLinks = @()
    $fencedPattern = '(?s)```.*?```'
    $inlinePattern = '`[^`\r\n]*`'
    $linkPattern = '\[\[([^\]]+)\]\]'

    foreach ($n in $noteMeta) {
        $rawText = Get-Content $n.File.FullName -Raw -ErrorAction SilentlyContinue
        if (-not $rawText) { continue }
        $cleaned = [regex]::Replace($rawText, $fencedPattern, '')
        $cleaned = [regex]::Replace($cleaned, $inlinePattern, '')

        foreach ($m in [regex]::Matches($cleaned, $linkPattern)) {
            $rawLink = $m.Groups[1].Value.Trim()
            $target = ($rawLink -split '\|', 2)[0]
            $target = ($target -split '#', 2)[0].Trim().Replace('\', '/')
            if (-not $target -or $target -match '^https?://') { continue }

            $checkedLinks++
            $targetLower = $target.ToLowerInvariant()
            $targetNoExt = if ($targetLower.EndsWith('.md')) {
                $targetLower.Substring(0, $targetLower.Length - 3)
            } else { $targetLower }

            $exists = $validTargets.Contains($target) -or $validTargets.Contains($targetNoExt)
            if (-not $exists) {
                $brokenLinks += "$($n.RelPath) -> [[$rawLink]]"
            } else {
                if ($incoming.ContainsKey($targetNoExt)) {
                    $incoming[$targetNoExt]++
                } elseif ($baseToKeys.ContainsKey($targetNoExt)) {
                    foreach ($k in $baseToKeys[$targetNoExt]) { $incoming[$k]++ }
                }
            }
        }
    }

    if (-not $SkipLinks) {
        if ($brokenLinks.Count -eq 0) {
            Write-Host "[PASS] Wikilinks: $checkedLinks checked, 0 broken"
        } else {
            $warns++
            $sample = ($brokenLinks | Select-Object -First 5) -join ', '
            $extra = if ($brokenLinks.Count -gt 5) { ", +$($brokenLinks.Count - 5) more" } else { '' }
            Write-Host "[WARN] Broken wikilinks: $($brokenLinks.Count) ($sample$extra)"
        }
    }

    if (-not $SkipOrphans) {
        $excludeRoot = @('readme.md', 'index.md', 'home.md')
        if ($IndexFile) { $excludeRoot += $IndexFile.Replace('\', '/').ToLowerInvariant() }
        $orphans = @()
        foreach ($n in $noteMeta) {
            if ($excludeRoot -contains $n.RelPath.ToLowerInvariant()) { continue }
            if ($incoming[$n.RelNoExt] -eq 0) {
                $orphans += $n.RelPath
            }
        }
        if ($orphans.Count -eq 0) {
            Write-Host "[PASS] Orphan notes: 0"
        } else {
            $sample = ($orphans | Select-Object -First 5) -join ', '
            $extra = if ($orphans.Count -gt 5) { ", +$($orphans.Count - 5) more" } else { '' }
            Write-Host "[INFO] Orphan notes: $($orphans.Count) ($sample$extra)"
        }
    }
}

# 4. Large files (>$MaxFileSizeMB MB, excluding .git)
$limitBytes = [int64]$MaxFileSizeMB * 1MB
$largeFiles = @(Get-ChildItem $vaultRoot -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
    $rel = $_.FullName.Substring($vaultRoot.Length).TrimStart('\', '/')
    ($rel -notmatch '^\.git(\\|/|$)') -and ($_.Length -gt $limitBytes)
})
if ($largeFiles.Count -eq 0) {
    Write-Host "[PASS] Large files (>$MaxFileSizeMB MB): 0"
} else {
    $warns++
    $sample = ($largeFiles | Select-Object -First 5 | ForEach-Object {
        "$($_.Name) ($([math]::Round($_.Length / 1MB, 1)) MB)"
    }) -join ', '
    $extra = if ($largeFiles.Count -gt 5) { ", +$($largeFiles.Count - 5) more" } else { '' }
    Write-Host "[WARN] Large files (>$MaxFileSizeMB MB): $($largeFiles.Count) ($sample$extra)"
}

# 5. Optional index line count
if ($IndexFile) {
    $idxPath = Join-Path $vaultRoot $IndexFile
    if (Test-Path $idxPath) {
        $lines = (Get-Content $idxPath).Count
        $status = if ($lines -lt $MaxIndexLines) { 'PASS' } else { $fails++; 'FAIL' }
        Write-Host "[$status] $IndexFile lines: $lines (cap <$MaxIndexLines)"
    } else {
        $fails++
        Write-Host "[FAIL] $IndexFile missing"
    }
}

# 6. Optional Scheduled Tasks
foreach ($tn in $TaskNames) {
    $t = Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    if ($t) {
        $info = Get-ScheduledTaskInfo -TaskName $tn
        $status = if ($t.State -eq 'Ready' -and $info.LastTaskResult -eq 0) { 'PASS' } else { $warns++; 'WARN' }
        Write-Host "[$status] Task $tn : State=$($t.State), LastResult=$($info.LastTaskResult), Next=$($info.NextRunTime)"
    } else {
        $fails++
        Write-Host "[FAIL] Task $tn missing"
    }
}

# 7. Optional Latest Backup ZIP age
if ($BackupDir) {
    if (Test-Path $BackupDir) {
        $latest = Get-ChildItem $BackupDir -Filter '*.zip' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) {
            $ageH = [math]::Round(((Get-Date) - $latest.LastWriteTime).TotalHours, 1)
            $status = if ($ageH -le 36) { 'PASS' } else { $warns++; 'WARN' }
            Write-Host "[$status] Latest backup ZIP: $($latest.Name) ($([math]::Round($latest.Length / 1KB, 1)) KB, ${ageH}h old)"
        } else {
            $fails++
            Write-Host "[FAIL] No ZIP backup found in $BackupDir"
        }
    } else {
        $fails++
        Write-Host "[FAIL] Backup directory not reachable: $BackupDir"
    }
}

# 8. Optional Required files
if ($RequiredFiles.Count -gt 0) {
    $missing = @()
    foreach ($rel in $RequiredFiles) {
        if (-not (Test-Path (Join-Path $vaultRoot $rel))) { $missing += $rel }
    }
    if ($missing.Count -eq 0) {
        Write-Host "[PASS] Required files: $($RequiredFiles.Count)/$($RequiredFiles.Count) present"
    } else {
        $fails++
        Write-Host "[FAIL] Missing required files: $($missing -join ', ')"
    }
}

# 9. Git branch, dirty tree, and remote sync
if (Test-Path (Join-Path $vaultRoot '.git')) {
    Push-Location $vaultRoot
    try {
        $curBranch = git branch --show-current
        $dirty = @(git status --short)
        $aheadBehind = git rev-list --left-right --count "HEAD...origin/$Branch" 2>$null
    } finally {
        Pop-Location
    }
    $bStatus = if ($curBranch -eq $Branch) { 'PASS' } else { $warns++; 'WARN' }
    Write-Host "[$bStatus] Git branch: $curBranch | Uncommitted: $($dirty.Count) | Ahead/Behind origin/$Branch : $aheadBehind"
} else {
    Write-Host "[INFO] Git: not a Git repository"
}

if ($fails -eq 0) {
    Write-Host "=== OVERALL: PASS (0 fails, $warns warning(s)) ==="
    exit 0
} else {
    Write-Host "=== OVERALL: ATTENTION ($fails fail(s), $warns warning(s)) ==="
    exit 1
}
