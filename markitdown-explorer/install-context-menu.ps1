param(
    [string[]]$Extensions = @('.pdf', '.docx', '.pptx', '.xlsx'),
    [switch]$AutoInstall
)

$ErrorActionPreference = 'Stop'

$convertScript = Join-Path $PSScriptRoot 'convert-to-markdown.ps1'
if (-not (Test-Path $convertScript)) {
    throw "convert-to-markdown.ps1 not found at $convertScript"
}

# Check for MarkItDown CLI and optionally install via winget + uv
function Find-MarkItDown {
    $cmd = Get-Command markitdown -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $localExe = Join-Path $env:USERPROFILE '.local\bin\markitdown.exe'
    if (Test-Path $localExe) { return $localExe }
    return $null
}

function Find-Uv {
    $candidates = @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links\uv.exe",
        "$env:USERPROFILE\.local\bin\uv.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    $cmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

if (-not (Find-MarkItDown)) {
    $doInstall = $AutoInstall.IsPresent
    if (-not $doInstall) {
        $reply = Read-Host 'MarkItDown CLI not found. Install automatically via winget + uv? (y/N)'
        $doInstall = ($reply -match '^[Yy]')
    }
    if ($doInstall) {
        $uvExe = Find-Uv
        if (-not $uvExe) {
            Write-Output 'Installing uv via winget...'
            winget install --id=astral-sh.uv -e --accept-package-agreements --accept-source-agreements
            $uvExe = Find-Uv
        }
        if ($uvExe) {
            Write-Output 'Installing MarkItDown CLI via uv...'
            & $uvExe tool install markitdown
            & $uvExe tool update-shell
        }
    }
    if (-not (Find-MarkItDown)) {
        Write-Warning 'MarkItDown CLI is not installed yet. Install it later with: uv tool install markitdown'
    }
}

$cmdValue = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$convertScript`" -InputPath `"%1`""

foreach ($ext in $Extensions) {
    $shellKey = "HKCU:\Software\Classes\SystemFileAssociations\$ext\shell\MarkItDown"
    $cmdKey = "$shellKey\command"
    New-Item -Path $cmdKey -Force | Out-Null
    Set-ItemProperty -Path $shellKey -Name '(Default)' -Value 'Convert to Markdown (MarkItDown)'
    Set-ItemProperty -Path $cmdKey -Name '(Default)' -Value $cmdValue
    Write-Output "Registered context menu for $ext"
}

Write-Output 'Done. Right-click (or Shift+Right-click on Windows 11) a supported file to convert it.'
