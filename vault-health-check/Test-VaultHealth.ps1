param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$BackupDir = '',
    [string]$IndexFile = 'memory-index.md',
    [int]$MaxIndexLines = 50,
    [string[]]$TaskNames = @(),
    [string[]]$RequiredFiles = @(),
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Continue'
$fails = 0

Write-Host "=== Vault Health Check ($(Get-Date -Format 'dd-MM-yyyy HH:mm')) ==="

# 1. Index line count
$idxPath = Join-Path $VaultPath $IndexFile
if (Test-Path $idxPath) {
    $lines = (Get-Content $idxPath).Count
    $status = if ($lines -lt $MaxIndexLines) { 'PASS' } else { $fails++; 'FAIL' }
    Write-Host "[$status] $IndexFile lines: $lines (cap <$MaxIndexLines)"
} else {
    $fails++
    Write-Host "[FAIL] $IndexFile missing"
}

# 2. Obsidian JSON validity
$jsonFiles = Get-ChildItem (Join-Path $VaultPath '.obsidian') -Recurse -Filter '*.json' -ErrorAction SilentlyContinue
$badJson = @()
foreach ($jf in $jsonFiles) {
    try {
        Get-Content $jf.FullName -Raw | ConvertFrom-Json | Out-Null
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

# 3. Scheduled Tasks (optional)
foreach ($tn in $TaskNames) {
    $t = Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    if ($t) {
        $info = Get-ScheduledTaskInfo -TaskName $tn
        $status = if ($t.State -eq 'Ready' -and $info.LastTaskResult -eq 0) { 'PASS' } else { $fails++; 'WARN' }
        Write-Host "[$status] Task $tn : State=$($t.State), LastResult=$($info.LastTaskResult), Next=$($info.NextRunTime)"
    } else {
        $fails++
        Write-Host "[FAIL] Task $tn missing"
    }
}

# 4. Latest Backup ZIP age (optional)
if ($BackupDir) {
    if (Test-Path $BackupDir) {
        $latest = Get-ChildItem $BackupDir -Filter '*.zip' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) {
            $ageH = [math]::Round(((Get-Date) - $latest.LastWriteTime).TotalHours, 1)
            $status = if ($ageH -le 36) { 'PASS' } else { $fails++; 'WARN' }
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

# 5. Required files (optional)
if ($RequiredFiles.Count -gt 0) {
    $missing = @()
    foreach ($rel in $RequiredFiles) {
        if (-not (Test-Path (Join-Path $VaultPath $rel))) { $missing += $rel }
    }
    if ($missing.Count -eq 0) {
        Write-Host "[PASS] Required files: $($RequiredFiles.Count)/$($RequiredFiles.Count) present"
    } else {
        $fails++
        Write-Host "[FAIL] Missing required files: $($missing -join ', ')"
    }
}

# 6. Git branch, dirty tree, and remote sync
Push-Location $VaultPath
$curBranch = git branch --show-current
$dirty = @(git status --short)
$aheadBehind = git rev-list --left-right --count "HEAD...origin/$Branch" 2>$null
Pop-Location
$bStatus = if ($curBranch -eq $Branch) { 'PASS' } else { $fails++; 'WARN' }
Write-Host "[$bStatus] Git branch: $curBranch | Uncommitted: $($dirty.Count) | Ahead/Behind origin/$Branch : $aheadBehind"

if ($fails -eq 0) {
    Write-Host "=== OVERALL: PASS (0 issues) ==="
    exit 0
} else {
    Write-Host "=== OVERALL: ATTENTION ($fails issue(s)) ==="
    exit 1
}
