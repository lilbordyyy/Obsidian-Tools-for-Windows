param(
    [string]$TaskName = 'ObsidianVaultGitSync'
)

$ErrorActionPreference = 'Stop'

$tasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -eq $TaskName -and $_.TaskPath -eq '\' })
if ($tasks.Count -gt 0) {
    $tasks | ForEach-Object {
        Unregister-ScheduledTask -InputObject $_ -Confirm:$false
    }
    Write-Output "Removed scheduled task '$TaskName'."
} else {
    Write-Output "Scheduled task '$TaskName' not found."
}
