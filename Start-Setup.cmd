@echo off
setlocal

set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "SETUP_SCRIPT=%~dp0setup.ps1"

if not exist "%SETUP_SCRIPT%" (
    echo ERROR: setup.ps1 was not found next to Start-Setup.cmd.
    echo Extract the entire ZIP to a permanent folder such as C:\Tools, then run Start-Setup.cmd again.
    if not defined OBSIDIAN_TOOLS_NO_PAUSE (
        echo.
        pause
    )
    endlocal & exit /b 1
)

if not exist "%PS_EXE%" (
    echo ERROR: Windows PowerShell was not found at "%PS_EXE%".
    if not defined OBSIDIAN_TOOLS_NO_PAUSE (
        echo.
        pause
    )
    endlocal & exit /b 1
)

"%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -File "%SETUP_SCRIPT%"
set "EXIT_CODE=%ERRORLEVEL%"

if not "%EXIT_CODE%"=="0" (
    if not defined OBSIDIAN_TOOLS_NO_PAUSE (
        echo.
        pause
    )
)

endlocal & exit /b %EXIT_CODE%
