param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath
)

$ErrorActionPreference = 'Stop'

$localBin = Join-Path $env:USERPROFILE '.local\bin\markitdown.exe'
$markitdown = if (Test-Path $localBin) {
    $localBin
} else {
    $cmd = Get-Command markitdown -ErrorAction SilentlyContinue
    if ($cmd) { $cmd.Source } else { $null }
}

if (-not $markitdown) {
    throw "markitdown not found. Install it with: uv tool install markitdown"
}

$resolved = (Resolve-Path -LiteralPath $InputPath).Path
$parentDir = Split-Path -Path $resolved -Parent
$baseName = [System.IO.Path]::GetFileNameWithoutExtension($resolved)
$outputPath = Join-Path $parentDir "$baseName.md"

& $markitdown $resolved -o $outputPath
if ($LASTEXITCODE -ne 0) {
    throw "markitdown failed with exit code $LASTEXITCODE"
}
