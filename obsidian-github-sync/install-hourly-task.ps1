param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,
    [string]$TaskName = 'ObsidianVaultGitSync',
    [int]$IntervalHours = 1
)

$ErrorActionPreference = 'Stop'

$syncScript = Join-Path $PSScriptRoot 'sync-vault-github.ps1'
if (-not (Test-Path $syncScript)) {
    throw "sync-vault-github.ps1 not found at $syncScript"
}
if (-not (Test-Path (Join-Path $VaultPath '.git'))) {
    throw "Git repository not found at: $VaultPath"
}

$argLine = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$syncScript`" -VaultPath `"$VaultPath`""
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $argLine
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Hours $IntervalHours)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
Write-Output "Registered '$TaskName' to sync '$VaultPath' every $IntervalHours hour(s)."
