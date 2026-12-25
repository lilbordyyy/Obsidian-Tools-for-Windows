[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$TaskName = 'ObsidianVaultGitSync',
    [ValidateRange(1, 168)]
    [int]$IntervalHours = 1,
    [string]$Branch = 'main',
    [string]$Remote = 'origin',
    [switch]$NoFilenames
)

$ErrorActionPreference = 'Stop'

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

$syncScript = Join-Path $PSScriptRoot 'sync-vault-github.ps1'
if (-not (Test-Path -LiteralPath $syncScript)) {
    throw "sync-vault-github.ps1 not found at $syncScript"
}
if ($Branch -notmatch '^[A-Za-z0-9._/-]+$') {
    throw "Invalid branch name '$Branch'. Allowed characters: letters, digits, ., _, /, -."
}
if ($Remote -notmatch '^[A-Za-z0-9._/-]+$') {
    throw "Invalid remote name '$Remote'. Allowed characters: letters, digits, ., _, /, -."
}

$cleanVault = $VaultPath.Trim().Trim('"')
if ($cleanVault -notmatch '^[A-Za-z]:\\$') { $cleanVault = $cleanVault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath $cleanVault -PathType Container)) {
    throw "Vault folder not found: $cleanVault"
}
$resolvedVault = (Resolve-Path -LiteralPath $cleanVault).ProviderPath
if ($resolvedVault -notmatch '^[A-Za-z]:\\$') { $resolvedVault = $resolvedVault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath (Join-Path $resolvedVault '.git'))) {
    throw "Git repository not found at: $resolvedVault. Run 'git init -b main' and add an 'origin' remote first."
}

$git = Find-Git
Push-Location -LiteralPath $resolvedVault
try {
    $prevErr = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $remoteUrl = (& $git remote get-url $Remote 2>$null | Out-String).Trim()
    $userName = (& $git config user.name 2>$null | Out-String).Trim()
    $userEmail = (& $git config user.email 2>$null | Out-String).Trim()
    $ErrorActionPreference = $prevErr

    if (-not $remoteUrl) {
        throw "No '$Remote' remote configured in $resolvedVault. Add one with: git remote add $Remote <repo-url>"
    }
    if (-not (Test-Path -LiteralPath (Join-Path $resolvedVault '.gitignore') -PathType Leaf)) {
        Write-Warning "No .gitignore found in $resolvedVault. Add one before syncing so plugin data.json / .env / .trash/ are not pushed to GitHub."
    }
    if (-not $userName -or -not $userEmail) {
        Write-Warning "Git identity is missing (user.name/user.email). Commits will fail until you run:`n  git config --global user.name `"Your Name`"`n  git config --global user.email `"you@users.noreply.github.com`""
    }
} finally {
    Pop-Location
}

$psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$extraFlag = if ($NoFilenames) { ' -NoFilenames' } else { '' }
# Escape trailing backslash (e.g. drive root D:\) so it does not escape the closing quote in powershell.exe args
$cliVault = if ($resolvedVault.EndsWith('\')) { "$resolvedVault\" } else { $resolvedVault }
$argLine = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$syncScript`" -VaultPath `"$cliVault`" -Branch `"$Branch`" -Remote `"$Remote`"$extraFlag"
if ($PSCmdlet.ShouldProcess($TaskName, "Register scheduled task to sync '$resolvedVault' every $IntervalHours hour(s)")) {
    $action = New-ScheduledTaskAction -Execute $psExe -Argument $argLine
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) -RepetitionInterval (New-TimeSpan -Hours $IntervalHours)
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
    Write-Output "Registered '$TaskName' to sync '$resolvedVault' every $IntervalHours hour(s)."
    Write-Output "Logs: $env:LOCALAPPDATA\ObsidianVaultGitSync\sync.log"
    Write-Output 'Note: Do not move or delete this folder after installing, or run uninstall-hourly-task.ps1 first.'
}
