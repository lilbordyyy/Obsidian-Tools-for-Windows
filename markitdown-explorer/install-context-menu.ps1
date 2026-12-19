param(
    [string[]]$Extensions = @('.pdf', '.docx', '.pptx', '.xlsx')
)

$ErrorActionPreference = 'Stop'

$convertScript = Join-Path $PSScriptRoot 'convert-to-markdown.ps1'
if (-not (Test-Path $convertScript)) {
    throw "convert-to-markdown.ps1 not found at $convertScript"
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
