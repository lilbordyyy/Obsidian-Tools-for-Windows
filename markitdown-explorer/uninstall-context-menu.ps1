param(
    [string[]]$Extensions = @('.pdf', '.docx', '.pptx', '.xlsx')
)

$ErrorActionPreference = 'Stop'

foreach ($ext in $Extensions) {
    $shellKey = "HKCU:\Software\Classes\SystemFileAssociations\$ext\shell\MarkItDown"
    if (Test-Path $shellKey) {
        Remove-Item -Path $shellKey -Recurse -Force
        Write-Output "Removed context menu for $ext"
    }
}

Write-Output 'Uninstall complete.'
