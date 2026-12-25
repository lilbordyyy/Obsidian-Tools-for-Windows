param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,
    [int]$TimeoutSeconds = 120,
    [switch]$NoPopup
)

$ErrorActionPreference = 'Stop'

function Show-ErrorPopup {
    param([string]$Message)
    if ($NoPopup) {
        Write-Error $Message
        return
    }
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

    $resolved = (Resolve-Path -LiteralPath $InputPath).ProviderPath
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
    $proc = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        if ($markitdown.EndsWith('.cmd', [System.StringComparison]::OrdinalIgnoreCase) -or $markitdown.EndsWith('.bat', [System.StringComparison]::OrdinalIgnoreCase)) {
            $psi.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
            $psi.Arguments = "/d /c `"`"$markitdown`" `"$resolved`" -o `"$outputPath`"`""
        } else {
            $psi.FileName = $markitdown
            $psi.Arguments = "`"$resolved`" -o `"$outputPath`""
        }
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardOutput = $true
        $psi.EnvironmentVariables['PYTHONUTF8'] = '1'

        $proc = [System.Diagnostics.Process]::Start($psi)
        $stderrTask = $proc.StandardError.ReadToEndAsync()
        $stdoutTask = $proc.StandardOutput.ReadToEndAsync()

        $finished = $proc.WaitForExit($TimeoutSeconds * 1000)
        if (-not $finished) {
            try { $proc.Kill() } catch {}
            if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
                Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
            }
            throw "markitdown timed out after ${TimeoutSeconds}s and was stopped."
        }
        $proc.WaitForExit()
        $exitCode = $proc.ExitCode
        $detail = ($stderrTask.Result + "`n" + $stdoutTask.Result).Trim()
    } finally {
        if ($null -ne $proc) { $proc.Dispose() }
    }
    if ($exitCode -ne 0) {
        if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
            Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
        }
        throw "markitdown failed (exit code $exitCode).`n$detail"
    }
    if (-not (Test-Path -LiteralPath $outputPath -PathType Leaf) -or (Get-Item -LiteralPath $outputPath).Length -eq 0) {
        if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
            Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
        }
        throw "markitdown produced no output (empty file) for: $InputPath"
    }
} catch {
    Show-ErrorPopup $_.Exception.Message
    exit 1
}
