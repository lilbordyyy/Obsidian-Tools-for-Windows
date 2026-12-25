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
    [string]$Branch = 'main',
    [string]$Remote = 'origin'
)

$ErrorActionPreference = 'Continue'
$fails = 0
$warns = 0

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
    return $null
}

function Test-JsonText {
    param([string]$RawText)
    if ([string]::IsNullOrWhiteSpace($RawText)) { return $false }
    try {
        ConvertFrom-Json -InputObject $RawText -ErrorAction Stop | Out-Null
        return $true
    } catch {
        # Fallback for Windows PowerShell 5.1 default 2 MB JavaScriptSerializer limit
        try {
            Add-Type -AssemblyName System.Web.Extensions -ErrorAction Stop
            $serializer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
            $serializer.MaxJsonLength = [int]::MaxValue
            $null = $serializer.DeserializeObject($RawText)
            return $true
        } catch {
            return $false
        }
    }
}

$cleanVault = $VaultPath.Trim().Trim('"')
if ($cleanVault -notmatch '^[A-Za-z]:\\$') { $cleanVault = $cleanVault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath $cleanVault -PathType Container)) {
    Write-Host "[FAIL] Vault path not found: $cleanVault"
    exit 1
}

$vaultRoot = (Resolve-Path -LiteralPath $cleanVault).ProviderPath
if ($vaultRoot -notmatch '^[A-Za-z]:\\$') { $vaultRoot = $vaultRoot.TrimEnd('\', '/') }
$rootPrefixLen = if ($vaultRoot.EndsWith('\')) { $vaultRoot.Length } else { $vaultRoot.Length + 1 }

Write-Host "=== Vault Health Check ($(Get-Date -Format 'dd-MM-yyyy HH:mm')) ==="

# Single pruned directory walk (never descends into .git or .trash)
$limitBytes = [int64]$MaxFileSizeMB * 1MB
$obsidianJsonFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
$allVaultFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
$mdFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
$largeFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'

$stack = New-Object 'System.Collections.Generic.Stack[object]'
$stack.Push([PSCustomObject]@{
    Dir        = New-Object System.IO.DirectoryInfo $vaultRoot
    InObsidian = $false
    IsRoot     = $true
})

while ($stack.Count -gt 0) {
    $cur = $stack.Pop()
    try {
        foreach ($f in $cur.Dir.EnumerateFiles()) {
            if ($f.Length -gt $limitBytes) {
                $largeFiles.Add($f)
            }
            if ($cur.InObsidian) {
                if ($f.Extension -ieq '.json') {
                    $obsidianJsonFiles.Add($f)
                }
            } else {
                $allVaultFiles.Add($f)
                if ($f.Extension -ieq '.md') {
                    $mdFiles.Add($f)
                }
            }
        }
    } catch {
        # Skip unreadable directories/files
    }
    try {
        foreach ($sub in $cur.Dir.EnumerateDirectories()) {
            if ($cur.IsRoot -and ($sub.Name -ieq '.git' -or $sub.Name -ieq '.trash')) {
                continue
            }
            $stack.Push([PSCustomObject]@{
                Dir        = $sub
                InObsidian = ($cur.InObsidian -or ($cur.IsRoot -and $sub.Name -ieq '.obsidian'))
                IsRoot     = $false
            })
        }
    } catch {
        # Skip unreadable directories
    }
}

# 1. Obsidian JSON validity
$obsidianDir = Join-Path $vaultRoot '.obsidian'
if (Test-Path -LiteralPath $obsidianDir -PathType Container) {
    $badJson = New-Object 'System.Collections.Generic.List[string]'
    foreach ($jf in $obsidianJsonFiles) {
        $raw = $null
        try {
            $raw = [System.IO.File]::ReadAllText($jf.FullName, [System.Text.Encoding]::UTF8)
        } catch {
            $raw = $null
        }
        if ($null -eq $raw -or -not (Test-JsonText -RawText $raw)) {
            $badJson.Add($jf.FullName.Substring($rootPrefixLen))
        }
    }
    if ($badJson.Count -eq 0) {
        Write-Host "[PASS] Obsidian JSONs valid: $($obsidianJsonFiles.Count)/$($obsidianJsonFiles.Count)"
    } else {
        $fails++
        Write-Host "[FAIL] Invalid Obsidian JSONs: $($badJson -join ', ')"
    }
} else {
    Write-Host '[SKIP] No .obsidian folder found'
}

# 2. Broken [[wikilinks]] & 3. Orphan notes
if (-not $SkipLinks -or -not $SkipOrphans) {
    $validTargets = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $incoming = @{}
    $noteMeta = New-Object 'System.Collections.Generic.List[object]'

    foreach ($vf in $allVaultFiles) {
        $relPath = $vf.FullName.Substring($rootPrefixLen).Replace('\', '/')
        [void]$validTargets.Add($relPath)
        [void]$validTargets.Add($vf.Name)

        $parts = $relPath -split '/'
        for ($i = 1; $i -lt $parts.Length; $i++) {
            $suffix = ($parts[$i..($parts.Length - 1)]) -join '/'
            [void]$validTargets.Add($suffix)
            if ($vf.Extension -ieq '.md' -and $suffix.EndsWith('.md', [System.StringComparison]::OrdinalIgnoreCase)) {
                [void]$validTargets.Add($suffix.Substring(0, $suffix.Length - 3))
            }
        }

        if ($vf.Extension -ieq '.md') {
            $relNoExt = $relPath.Substring(0, $relPath.Length - 3)
            [void]$validTargets.Add($relNoExt)
            [void]$validTargets.Add($vf.BaseName)
        }
    }

    foreach ($mf in $mdFiles) {
        $relPath = $mf.FullName.Substring($rootPrefixLen).Replace('\', '/')
        $relNoExt = $relPath.Substring(0, $relPath.Length - 3)
        $incoming[$relNoExt.ToLowerInvariant()] = 0
        $noteMeta.Add([PSCustomObject]@{
            File      = $mf
            RelPath   = $relPath
            RelNoExt  = $relNoExt.ToLowerInvariant()
            BaseNoExt = $mf.BaseName.ToLowerInvariant()
        })
    }

    $baseToKeys = @{}
    $suffixToKeys = @{}
    if (-not $SkipOrphans) {
        foreach ($n in $noteMeta) {
            if (-not $baseToKeys.ContainsKey($n.BaseNoExt)) {
                $baseToKeys[$n.BaseNoExt] = New-Object 'System.Collections.Generic.List[string]'
            }
            $baseToKeys[$n.BaseNoExt].Add($n.RelNoExt)

            $parts = $n.RelNoExt -split '/'
            for ($i = 1; $i -lt $parts.Length; $i++) {
                $suffix = ($parts[$i..($parts.Length - 1)]) -join '/'
                if (-not $suffixToKeys.ContainsKey($suffix)) {
                    $suffixToKeys[$suffix] = New-Object 'System.Collections.Generic.List[string]'
                }
                $suffixToKeys[$suffix].Add($n.RelNoExt)
            }
        }
    }

    $checkedLinks = 0
    $brokenLinks = New-Object 'System.Collections.Generic.List[string]'
    $rxOpts = [System.Text.RegularExpressions.RegexOptions]::Compiled
    $rxFencedBacktick = New-Object System.Text.RegularExpressions.Regex '(?ms)^[ \t>]*(`{3,})[^\r\n]*\r?\n.*?^[ \t>]*\1\s*$', $rxOpts
    $rxFencedTilde = New-Object System.Text.RegularExpressions.Regex '(?ms)^[ \t>]*(~{3,})[^\r\n]*\r?\n.*?^[ \t>]*\1\s*$', $rxOpts
    $rxObsidianComment = New-Object System.Text.RegularExpressions.Regex '(?s)%%.*?%%', $rxOpts
    $rxHtmlComment = New-Object System.Text.RegularExpressions.Regex '(?s)<!--.*?-->', $rxOpts
    $rxInlineMulti = New-Object System.Text.RegularExpressions.Regex '(`{2,})[\s\S]*?\1', $rxOpts
    $rxInlineSingle = New-Object System.Text.RegularExpressions.Regex '`[^`\r\n]*`', $rxOpts
    $rxLink = New-Object System.Text.RegularExpressions.Regex '\[\[([^\]\r\n]+)\]\]', $rxOpts
    $ord = [System.StringComparison]::Ordinal

    foreach ($n in $noteMeta) {
        $rawText = $null
        try {
            $rawText = [System.IO.File]::ReadAllText($n.File.FullName, [System.Text.Encoding]::UTF8)
        } catch {
            continue
        }
        if ([string]::IsNullOrEmpty($rawText) -or $rawText.IndexOf('[[', $ord) -lt 0) { continue }

        $cleaned = $rawText
        if ($cleaned.IndexOf('```', $ord) -ge 0) { $cleaned = $rxFencedBacktick.Replace($cleaned, '') }
        if ($cleaned.IndexOf('~~~', $ord) -ge 0) { $cleaned = $rxFencedTilde.Replace($cleaned, '') }
        if ($cleaned.IndexOf('%%', $ord) -ge 0) { $cleaned = $rxObsidianComment.Replace($cleaned, '') }
        if ($cleaned.IndexOf('<!--', $ord) -ge 0) { $cleaned = $rxHtmlComment.Replace($cleaned, '') }
        if ($cleaned.IndexOf('``', $ord) -ge 0) { $cleaned = $rxInlineMulti.Replace($cleaned, '') }
        if ($cleaned.IndexOf('`', $ord) -ge 0) { $cleaned = $rxInlineSingle.Replace($cleaned, '') }

        foreach ($m in $rxLink.Matches($cleaned)) {
            $rawLink = $m.Groups[1].Value.Trim()
            # Handle escaped pipes inside Markdown tables ([[Note\|Alias]])
            $target = ($rawLink -split '\|', 2)[0].TrimEnd('\')
            $target = ($target -split '#', 2)[0].Trim().Replace('\', '/')
            $target = ($target -replace '^(\./)+', '').TrimStart('/')
            if (-not $target -or $target -match '^https?://' -or $target -match '\{\{.*\}\}' -or $target -match '<%.*%>') { continue }

            $checkedLinks++
            $targetLower = $target.ToLowerInvariant()
            $targetNoExt = if ($targetLower.EndsWith('.md')) {
                $targetLower.Substring(0, $targetLower.Length - 3)
            } else { $targetLower }

            $exists = $validTargets.Contains($target) -or $validTargets.Contains($targetNoExt)
            if (-not $exists) {
                $brokenLinks.Add("$($n.RelPath) -> [[$rawLink]]")
            } elseif (-not $SkipOrphans) {
                if ($incoming.ContainsKey($targetNoExt)) {
                    if ($targetNoExt -ne $n.RelNoExt) { $incoming[$targetNoExt]++ }
                } elseif ($suffixToKeys.ContainsKey($targetNoExt)) {
                    foreach ($k in $suffixToKeys[$targetNoExt]) {
                        if ($k -ne $n.RelNoExt) { $incoming[$k]++ }
                    }
                } elseif ($baseToKeys.ContainsKey($targetNoExt)) {
                    foreach ($k in $baseToKeys[$targetNoExt]) {
                        if ($k -ne $n.RelNoExt) { $incoming[$k]++ }
                    }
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
        if ($IndexFile) {
            $normIdx = ($IndexFile.Replace('\', '/') -replace '^(\./)+', '').TrimStart('/').ToLowerInvariant()
            if (-not $normIdx.EndsWith('.md')) { $normIdx += '.md' }
            $excludeRoot += $normIdx
        }
        $orphans = New-Object 'System.Collections.Generic.List[string]'
        foreach ($n in $noteMeta) {
            if ($excludeRoot -contains $n.RelPath.ToLowerInvariant()) { continue }
            if ($incoming[$n.RelNoExt] -eq 0) {
                $orphans.Add($n.RelPath)
            }
        }
        if ($orphans.Count -eq 0) {
            Write-Host '[PASS] Orphan notes: 0'
        } else {
            $sample = ($orphans | Select-Object -First 5) -join ', '
            $extra = if ($orphans.Count -gt 5) { ", +$($orphans.Count - 5) more" } else { '' }
            Write-Host "[INFO] Orphan notes: $($orphans.Count) ($sample$extra)"
        }
    }
}

# 4. Large files (>$MaxFileSizeMB MB, excluding .git and .trash)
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
    $normIdxPath = ($IndexFile.Replace('\', '/') -replace '^(\./)+', '').TrimStart('/')
    if (-not $normIdxPath.EndsWith('.md', [System.StringComparison]::OrdinalIgnoreCase)) { $normIdxPath += '.md' }
    $idxPath = Join-Path $vaultRoot $normIdxPath
    if (Test-Path -LiteralPath $idxPath -PathType Leaf) {
        $lines = @(Get-Content -LiteralPath $idxPath -Encoding UTF8).Count
        $status = if ($lines -lt $MaxIndexLines) { 'PASS' } else { $fails++; 'FAIL' }
        Write-Host "[$status] $normIdxPath lines: $lines (cap <$MaxIndexLines)"
    } else {
        $fails++
        Write-Host "[FAIL] $normIdxPath missing"
    }
}

# 6. Optional Scheduled Tasks (exact name match, root folder; single query)
if ($TaskNames.Count -gt 0) {
    $rootTasksByName = @{}
    foreach ($task in @(Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue)) {
        $rootTasksByName[$task.TaskName] = $task
    }
    foreach ($tn in $TaskNames) {
        $t = if ($rootTasksByName.ContainsKey($tn)) { $rootTasksByName[$tn] } else { $null }
        if ($t) {
            $info = Get-ScheduledTaskInfo -TaskName $t.TaskName -TaskPath $t.TaskPath
            if ($t.State -eq 'Disabled') {
                $warns++
                Write-Host "[WARN] Task $tn : State=Disabled"
            } elseif ($t.State -eq 'Running') {
                Write-Host "[INFO] Task $tn : State=Running, Next=$($info.NextRunTime)"
            } elseif ($info.LastTaskResult -eq 267011) {
                Write-Host "[INFO] Task $tn : State=$($t.State), has not run yet, Next=$($info.NextRunTime)"
            } elseif ($t.State -eq 'Ready' -and $info.LastTaskResult -eq 0) {
                Write-Host "[PASS] Task $tn : State=$($t.State), LastResult=0, Next=$($info.NextRunTime)"
            } else {
                $warns++
                Write-Host "[WARN] Task $tn : State=$($t.State), LastResult=$($info.LastTaskResult), Next=$($info.NextRunTime)"
            }
        } else {
            $fails++
            Write-Host "[FAIL] Task $tn missing"
        }
    }
}

# 7. Optional Latest Backup ZIP age
if ($BackupDir) {
    if (Test-Path -LiteralPath $BackupDir -PathType Container) {
        $latest = Get-ChildItem -LiteralPath $BackupDir -Filter '*.zip' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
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
    $missing = New-Object 'System.Collections.Generic.List[string]'
    foreach ($rel in $RequiredFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $vaultRoot $rel))) { $missing.Add($rel) }
    }
    if ($missing.Count -eq 0) {
        Write-Host "[PASS] Required files: $($RequiredFiles.Count)/$($RequiredFiles.Count) present"
    } else {
        $fails++
        Write-Host "[FAIL] Missing required files: $($missing -join ', ')"
    }
}

# 9. Git branch, dirty tree, and remote sync
if (Test-Path -LiteralPath (Join-Path $vaultRoot '.git')) {
    $git = Find-Git
    if (-not $git) {
        Write-Host '[WARN] Git repository detected, but git executable was not found'
        $warns++
    } else {
        Push-Location -LiteralPath $vaultRoot
        try {
            $insideRes = (& $git rev-parse --is-inside-work-tree 2>$null | Out-String).Trim()
            $insideExit = $LASTEXITCODE
            if ($insideExit -ne 0 -or $insideRes -ne 'true') {
                $statusExit = 1
                $statusOut = @('Folder contains .git, but is not a valid Git working tree.')
            } else {
                $statusOut = & $git status --short 2>&1
                $statusExit = $LASTEXITCODE
                $curBranch = (& $git branch --show-current 2>$null | Out-String).Trim()
                if (-not $curBranch) { $curBranch = '(detached)' }
                $abRaw = (& $git rev-list --left-right --count "HEAD...$Remote/$Branch" 2>$null | Out-String).Trim()
                $abExit = $LASTEXITCODE
            }
        } finally {
            Pop-Location
        }
        if ($statusExit -ne 0) {
            $warns++
            $errMsg = (($statusOut | ForEach-Object { $_.ToString() }) -join ' ').Trim()
            Write-Host "[WARN] Git status failed: $errMsg"
        } else {
            $dirty = @($statusOut | Where-Object { $_ -and $_.ToString().Trim() })
            $abText = if ($abExit -eq 0 -and $abRaw -match '^(\d+)\s+(\d+)$') {
                "ahead $($Matches[1]) / behind $($Matches[2])"
            } else {
                'no upstream'
            }
            $bStatus = if ($curBranch -eq $Branch) { 'PASS' } else { $warns++; 'WARN' }
            Write-Host "[$bStatus] Git branch: $curBranch | Uncommitted: $($dirty.Count) | vs $Remote/$Branch : $abText"
        }
    }
} else {
    Write-Host '[INFO] Git: not a Git repository'
}

if ($fails -eq 0) {
    Write-Host "=== OVERALL: PASS (0 fails, $warns warning(s)) ==="
    exit 0
} else {
    Write-Host "=== OVERALL: ATTENTION ($fails fail(s), $warns warning(s)) ==="
    exit 1
}
