param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath
)

$ErrorActionPreference = 'Stop'

function Show-ErrorPopup {
    param([string]$Message)
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.MessageBox]::Show(
            $Message,
            'MarkItDown Converter',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    } catch {
        Write-Error $Message
    }
}

try {
    $cmd = Get-Command markitdown -ErrorAction SilentlyContinue
    $localBin = Join-Path $env:USERPROFILE '.local\bin\markitdown.exe'
    $markitdown = if ($cmd) {
        $cmd.Source
    } elseif (Test-Path -LiteralPath $localBin) {
        $localBin
    } else {
        $null
    }

    if (-not $markitdown) {
        throw 'markitdown not found. Install it with: uv tool install "markitdown[pdf,docx,pptx,xlsx]"'
    }

    if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
        throw "Input file not found: $InputPath"
    }

    $resolved = (Resolve-Path -LiteralPath $InputPath).Path
    $parentDir = Split-Path -Path $resolved -Parent
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($resolved)
    $outputPath = Join-Path $parentDir "$baseName.md"

    # Never overwrite an existing Markdown note with the same name
    $counter = 1
    while (Test-Path -LiteralPath $outputPath) {
        $outputPath = Join-Path $parentDir "$baseName-$counter.md"
        $counter++
    }

    $env:PYTHONUTF8 = '1'
    $errOutput = & $markitdown $resolved -o $outputPath 2>&1
    if ($LASTEXITCODE -ne 0) {
        $detail = ($errOutput | Out-String).Trim()
        throw "markitdown failed (exit code $LASTEXITCODE).`n$detail"
    }
} catch {
    Show-ErrorPopup $_.Exception.Message
    exit 1
}
