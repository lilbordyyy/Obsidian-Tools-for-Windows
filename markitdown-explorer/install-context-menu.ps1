[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Extensions = @('.pdf', '.docx', '.pptx', '.xlsx'),
    [switch]$AutoInstall
)

$ErrorActionPreference = 'Stop'

$convertScript = Join-Path $PSScriptRoot 'convert-to-markdown.ps1'
if (-not (Test-Path -LiteralPath $convertScript)) {
    throw "convert-to-markdown.ps1 not found at $convertScript"
}

function Find-MarkItDown {
    $cmd = Get-Command markitdown -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $localExe = Join-Path $env:USERPROFILE '.local\bin\markitdown.exe'
    if (Test-Path -LiteralPath $localExe) { return $localExe }
    return $null
}

function Find-Uv {
    $candidates = @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links\uv.exe",
        "$env:USERPROFILE\.local\bin\uv.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c) { return $c }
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
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                Write-Output 'Installing uv via winget...'
                winget install --id=astral-sh.uv -e --accept-package-agreements --accept-source-agreements
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "winget exited with code $LASTEXITCODE. Install uv manually from https://docs.astral.sh/uv/"
                }
                # Refresh PATH from Machine + User registry so newly installed uv is found
                $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
                $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
                $env:Path = "$machinePath;$userPath"
                $uvExe = Find-Uv
            } else {
                Write-Warning 'winget not found. Install uv manually from https://docs.astral.sh/uv/ and then run: uv tool install "markitdown[pdf,docx,pptx,xlsx]"'
            }
        }
        if ($uvExe) {
            Write-Output 'Installing MarkItDown CLI with PDF/Office extras via uv...'
            & $uvExe tool install 'markitdown[pdf,docx,pptx,xlsx]'
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "uv tool install failed with exit code $LASTEXITCODE."
            } else {
                & $uvExe tool update-shell
            }
        }
    }
    if (-not (Find-MarkItDown)) {
        Write-Warning 'MarkItDown CLI is not installed yet. Install it later with: uv tool install "markitdown[pdf,docx,pptx,xlsx]"'
    }
}

$psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$cmdValue = "`"$psExe`" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$convertScript`" -InputPath `"%1`""

foreach ($rawExt in $Extensions) {
    $ext = $rawExt.Trim()
    if (-not $ext) { continue }
    if (-not $ext.StartsWith('.')) { $ext = ".$ext" }
    $shellKey = "HKCU:\Software\Classes\SystemFileAssociations\$ext\shell\MarkItDown"
    $cmdKey = "$shellKey\command"
    if ($PSCmdlet.ShouldProcess($shellKey, "Register MarkItDown context menu for $ext")) {
        New-Item -Path $cmdKey -Force | Out-Null
        Set-ItemProperty -LiteralPath $shellKey -Name '(Default)' -Value 'Convert to Markdown (MarkItDown)'
        Set-ItemProperty -LiteralPath $cmdKey -Name '(Default)' -Value $cmdValue
        Write-Output "Registered context menu for $ext"
    }
}

Write-Output 'Done. Right-click (or Shift+Right-click on Windows 11) a supported file to convert it.'
Write-Output 'Note: Do not move or delete this folder after installing, or run uninstall-context-menu.ps1 first.'
