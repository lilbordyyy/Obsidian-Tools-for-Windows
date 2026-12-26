$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$vaultCheckScript = Join-Path $repoRoot 'vault-health-check\Test-VaultHealth.ps1'
$syncScript = Join-Path $repoRoot 'obsidian-github-sync\sync-vault-github.ps1'
$convertScript = Join-Path $repoRoot 'markitdown-explorer\convert-to-markdown.ps1'
$installMenuScript = Join-Path $repoRoot 'markitdown-explorer\install-context-menu.ps1'
$uninstallMenuScript = Join-Path $repoRoot 'markitdown-explorer\uninstall-context-menu.ps1'
$installTaskScript = Join-Path $repoRoot 'obsidian-github-sync\install-hourly-task.ps1'
$uninstallTaskScript = Join-Path $repoRoot 'obsidian-github-sync\uninstall-hourly-task.ps1'
$setupScript = Join-Path $repoRoot 'setup.ps1'

$passed = 0
$failed = 0

function Invoke-Test {
    param(
        [string]$Name,
        [scriptblock]$Body
    )
    try {
        & $Body
        Write-Host "[PASS] $Name" -ForegroundColor Green
        $script:passed++
    } catch {
        Write-Host "[FAIL] $Name :: $($_.Exception.Message)" -ForegroundColor Red
        $script:failed++
    }
}

function Assert-True {
    param([bool]$Condition, [string]$Message = 'Expected condition to be true.')
    if (-not $Condition) { throw $Message }
}

function Assert-Contains {
    param([string]$Text, [string]$Substring, [string]$Message = '')
    if ($Text.IndexOf($Substring, [System.StringComparison]::Ordinal) -lt 0) {
        $hint = if ($Message) { "$Message " } else { '' }
        throw "${hint}Expected output to contain '$Substring'. Actual:`n$Text"
    }
}

function Invoke-TestGit {
    param([string[]]$GitArgs)
    $prevErr = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & git @GitArgs 2>&1
        return [PSCustomObject]@{
            ExitCode = $LASTEXITCODE
            Output   = ($out | Out-String)
        }
    } finally {
        $ErrorActionPreference = $prevErr
    }
}

function Invoke-PsScript {
    param(
        [string]$ScriptPath,
        [string[]]$Arguments = @(),
        [hashtable]$EnvOverrides = @{}
    )
    $prevEnv = @{}
    foreach ($k in $EnvOverrides.Keys) {
        $prevEnv[$k] = [Environment]::GetEnvironmentVariable($k, 'Process')
        [Environment]::SetEnvironmentVariable($k, $EnvOverrides[$k], 'Process')
    }
    $exe = (Get-Process -Id $PID).Path
    $prevErr = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $exe -NoProfile -ExecutionPolicy Bypass -File $ScriptPath @Arguments 2>&1
        return [PSCustomObject]@{
            ExitCode = $LASTEXITCODE
            Output   = ($out | Out-String)
        }
    } finally {
        $ErrorActionPreference = $prevErr
        foreach ($k in $EnvOverrides.Keys) {
            [Environment]::SetEnvironmentVariable($k, $prevEnv[$k], 'Process')
        }
    }
}

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $dir = Split-Path -Path $Path -Parent
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("obsidian-tools-tests-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null

try {
    # ------------------------------------------------------------
    # 1. Test-VaultHealth.ps1
    # ------------------------------------------------------------
    Invoke-Test 'VaultHealth: valid JSON, wikilinks, subfolder suffix non-orphan, IndexFile without .md' {
        $vault = Join-Path $tempRoot 'vault-ok'
        Write-Utf8NoBom (Join-Path $vault '.obsidian\app.json') '{"strictLineBreaks":false}'
        $homeContent = @'
Links: [[Sub/DeepNote]] [[DeepNote\|Alias]] [[image.png]] [[Note#Heading]] [[{{date:MM-YYYY}}]] [[<% tp.date.now() %>]]
```md
[[IgnoredInFence]]
```
%%[[IgnoredComment]]%% <!--[[IgnoredHtml]]--> `[[IgnoredInline]]`
'@
        Write-Utf8NoBom (Join-Path $vault 'HomeIndex.md') $homeContent
        Write-Utf8NoBom (Join-Path $vault 'Folder\Sub\DeepNote.md') 'Back to [[HomeIndex]].'
        Write-Utf8NoBom (Join-Path $vault 'Note.md') 'Linked via heading.'
        Write-Utf8NoBom (Join-Path $vault 'Attachments\image.png') 'png-bytes'

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @('-VaultPath', $vault, '-IndexFile', 'HomeIndex', '-MaxIndexLines', '50')
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[PASS] Obsidian JSONs valid: 1/1'
        Assert-Contains $res.Output '0 broken'
        Assert-Contains $res.Output '[PASS] Orphan notes: 0'
        Assert-Contains $res.Output '[PASS] HomeIndex.md lines:'
    }

    Invoke-Test 'VaultHealth: nested notes, alias wikilinks, and heading links' {
        $vault = Join-Path $tempRoot 'vault-nested-links'
        Write-Utf8NoBom (Join-Path $vault 'Home.md') '[[Note|Alias]] [[Note#Section]] [[Archive/Nested/Note]]'
        Write-Utf8NoBom (Join-Path $vault 'Archive\Nested\Note.md') '# Section'

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @('-VaultPath', $vault)
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[PASS] Wikilinks: 3 checked, 0 broken'
        Assert-Contains $res.Output '[PASS] Orphan notes: 0'
    }

    Invoke-Test 'VaultHealth: detects broken wikilinks and empty/corrupt JSON' {
        $vault = Join-Path $tempRoot 'vault-bad'
        Write-Utf8NoBom (Join-Path $vault '.obsidian\broken.json') '{not-json'
        Write-Utf8NoBom (Join-Path $vault '.obsidian\empty.json') '   '
        Write-Utf8NoBom (Join-Path $vault 'A.md') 'Broken link [[DoesNotExist]]'

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @('-VaultPath', $vault)
        Assert-True ($res.ExitCode -eq 1) "Expected exit 1, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[FAIL] Invalid Obsidian JSONs:'
        Assert-Contains $res.Output 'broken.json'
        Assert-Contains $res.Output 'empty.json'
        Assert-Contains $res.Output '[WARN] Broken wikilinks: 1'
    }

    Invoke-Test 'VaultHealth: handles bracket path [test] vault' {
        $vault = Join-Path $tempRoot 'vault [brackets]'
        Write-Utf8NoBom (Join-Path $vault '.obsidian\app.json') '{}'
        Write-Utf8NoBom (Join-Path $vault 'index.md') 'See [[Target]].'
        Write-Utf8NoBom (Join-Path $vault 'Target.md') 'Hi.'

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @('-VaultPath', $vault)
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[PASS] Obsidian JSONs valid: 1/1'
        Assert-Contains $res.Output '0 broken'
    }

    Invoke-Test 'VaultHealth: fails cleanly on missing vault path' {
        $missing = Join-Path $tempRoot 'does-not-exist'
        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @('-VaultPath', $missing)
        Assert-True ($res.ExitCode -eq 1) "Expected exit 1, got $($res.ExitCode)"
        Assert-Contains $res.Output '[FAIL] Vault path not found'
    }

    # ------------------------------------------------------------
    # 2. sync-vault-github.ps1
    # ------------------------------------------------------------
    $hasGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
    if ($hasGit) {
        Invoke-Test 'GitSync: commits, pushes to bare remote, pulls updates, and skips clean no-op' {
            $bare = Join-Path $tempRoot 'remote.git'
            $work1 = Join-Path $tempRoot 'work1'
            $work2 = Join-Path $tempRoot 'work2'
            $logFile = Join-Path $tempRoot 'sync.log'

            $g = Invoke-TestGit @('init', '--bare', '-b', 'main', $bare)
            Assert-True ($g.ExitCode -eq 0) "git init --bare failed: $($g.Output)"

            $g = Invoke-TestGit @('clone', $bare, $work1)
            Assert-True ($g.ExitCode -eq 0) "git clone work1 failed: $($g.Output)"
            Push-Location -LiteralPath $work1
            try {
                [void](Invoke-TestGit @('config', 'user.name', 'Test User'))
                [void](Invoke-TestGit @('config', 'user.email', 'test@example.com'))
                [void](Invoke-TestGit @('checkout', '-B', 'main'))
                Write-Utf8NoBom (Join-Path $work1 'First.md') 'hello'
                $r1 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $work1, '-Branch', 'main', '-Remote', 'origin', '-LogPath', $logFile)
                Assert-True ($r1.ExitCode -eq 0) "First sync failed: $($r1.Output)"
                Assert-Contains $r1.Output 'Synced vault to GitHub'

                $r2 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $work1, '-Branch', 'main', '-Remote', 'origin', '-LogPath', $logFile)
                Assert-True ($r2.ExitCode -eq 0) "Second sync failed: $($r2.Output)"
                Assert-Contains $r2.Output 'No vault changes to sync.'
            } finally {
                Pop-Location
            }

            $g = Invoke-TestGit @('clone', $bare, $work2)
            Assert-True ($g.ExitCode -eq 0) "git clone work2 failed: $($g.Output)"
            Push-Location -LiteralPath $work2
            try {
                [void](Invoke-TestGit @('config', 'user.name', 'Test User 2'))
                [void](Invoke-TestGit @('config', 'user.email', 'test2@example.com'))
                Write-Utf8NoBom (Join-Path $work2 'Remote.md') 'from remote'
                [void](Invoke-TestGit @('add', '-A'))
                [void](Invoke-TestGit @('commit', '-m', 'remote update'))
                $gPush = Invoke-TestGit @('push', 'origin', 'main')
                Assert-True ($gPush.ExitCode -eq 0) "work2 push failed: $($gPush.Output)"
            } finally {
                Pop-Location
            }

            $r3 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $work1, '-Branch', 'main', '-Remote', 'origin', '-LogPath', $logFile)
            Assert-True ($r3.ExitCode -eq 0) "Pull sync failed: $($r3.Output)"
            Assert-Contains $r3.Output 'Pulled remote updates'
            Assert-True (Test-Path -LiteralPath (Join-Path $work1 'Remote.md')) 'Remote.md was not pulled into work1'

            # Verify -NoFilenames hides note names
            Write-Utf8NoBom (Join-Path $work1 'SecretNote.md') 'top secret'
            $r4 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $work1, '-Branch', 'main', '-Remote', 'origin', '-NoFilenames', '-LogPath', $logFile)
            Assert-True ($r4.ExitCode -eq 0) "-NoFilenames sync failed: $($r4.Output)"
            $lastMsg = (Invoke-TestGit @('-C', $work1, 'log', '-1', '--pretty=%s')).Output.Trim()
            Assert-True ($lastMsg.IndexOf('SecretNote', [System.StringComparison]::Ordinal) -lt 0) "Commit message leaked filename: $lastMsg"
        }

        Invoke-Test 'GitSync: skips active MERGE_HEAD and detached HEAD safely' {
            $repo = Join-Path $tempRoot 'sync-guards'
            $logFile = Join-Path $tempRoot 'sync-guards.log'
            New-Item -ItemType Directory -Force -Path $repo | Out-Null
            [void](Invoke-TestGit @('-C', $repo, 'init', '-b', 'main'))
            [void](Invoke-TestGit @('-C', $repo, 'config', 'user.name', 'Test User'))
            [void](Invoke-TestGit @('-C', $repo, 'config', 'user.email', 'test@example.com'))
            Write-Utf8NoBom (Join-Path $repo 'Note.md') 'seed'
            [void](Invoke-TestGit @('-C', $repo, 'add', '-A'))
            [void](Invoke-TestGit @('-C', $repo, 'commit', '-m', 'init'))

            # MERGE_HEAD guard
            $mergeHead = Join-Path $repo '.git\MERGE_HEAD'
            Write-Utf8NoBom $mergeHead '0000000000000000000000000000000000000000'
            $r1 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $repo, '-LogPath', $logFile)
            Assert-True ($r1.ExitCode -eq 0) "MERGE_HEAD guard failed: $($r1.Output)"
            Assert-Contains $r1.Output 'SKIP: Active Git state (MERGE_HEAD)'
            Remove-Item -LiteralPath $mergeHead -Force

            # Detached HEAD guard
            [void](Invoke-TestGit @('-C', $repo, 'checkout', '--detach', 'HEAD'))
            $r2 = Invoke-PsScript -ScriptPath $syncScript -Arguments @('-VaultPath', $repo, '-LogPath', $logFile)
            Assert-True ($r2.ExitCode -eq 0) "Detached HEAD guard failed: $($r2.Output)"
            Assert-Contains $r2.Output 'SKIP: Detached HEAD'
        }
    } else {
        Write-Host '[SKIP] Git not available; skipping GitSync runtime tests.' -ForegroundColor Yellow
    }

    # ------------------------------------------------------------
    # 3. convert-to-markdown.ps1 (overwrite guard & partial cleanup)
    # ------------------------------------------------------------
    Invoke-Test 'ConvertToMarkdown: overwrite guard creates -1.md and handles [brackets]' {
        $fakeBin = Join-Path $tempRoot 'fake-bin'
        $workDir = Join-Path $tempRoot 'docs [test]'
        New-Item -ItemType Directory -Force -Path $fakeBin | Out-Null
        New-Item -ItemType Directory -Force -Path $workDir | Out-Null

        # Mock markitdown.cmd shim placed first on PATH
        $shim = @'
@echo off
echo Converted OK > "%~3"
exit /b 0
'@
        Write-Utf8NoBom (Join-Path $fakeBin 'markitdown.cmd') $shim
        $inputFile = Join-Path $workDir 'sample.pdf'
        Write-Utf8NoBom $inputFile 'fake-pdf'
        Write-Utf8NoBom (Join-Path $workDir 'sample.md') 'existing note'

        $newPath = "$fakeBin;$env:PATH"
        $res = Invoke-PsScript -ScriptPath $convertScript -Arguments @('-InputPath', $inputFile, '-NoPopup') -EnvOverrides @{ PATH = $newPath }
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-True (Test-Path -LiteralPath (Join-Path $workDir 'sample-1.md')) 'Expected sample-1.md to be created'
        $orig = Get-Content -LiteralPath (Join-Path $workDir 'sample.md') -Raw
        Assert-Contains $orig 'existing note' 'Existing sample.md was overwritten!'
    }

    Invoke-Test 'ConvertToMarkdown: removes partial output file when markitdown fails' {
        $fakeBin = Join-Path $tempRoot 'fake-fail-bin'
        $workDir = Join-Path $tempRoot 'docs-fail'
        New-Item -ItemType Directory -Force -Path $fakeBin | Out-Null
        New-Item -ItemType Directory -Force -Path $workDir | Out-Null

        $shim = @'
@echo off
echo partial garbage > "%~3"
echo mock failure 1>&2
exit /b 2
'@
        Write-Utf8NoBom (Join-Path $fakeBin 'markitdown.cmd') $shim
        $inputFile = Join-Path $workDir 'bad.pdf'
        Write-Utf8NoBom $inputFile 'fake-pdf'

        $newPath = "$fakeBin;$env:PATH"
        $res = Invoke-PsScript -ScriptPath $convertScript -Arguments @('-InputPath', $inputFile, '-NoPopup') -EnvOverrides @{ PATH = $newPath }
        Assert-True ($res.ExitCode -eq 1) "Expected exit 1 on failure, got $($res.ExitCode)"
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $workDir 'bad.md'))) 'Partial output bad.md was not cleaned up!'
    }

    # ------------------------------------------------------------
    # 4. Script AST & helper checks
    # ------------------------------------------------------------
    Invoke-Test 'Setup & install-hourly-task preserve drive-root handling' {
        $setupText = Get-Content -LiteralPath $setupScript -Raw -Encoding UTF8
        Assert-Contains $setupText '^[A-Za-z]:[/\\]?$' 'setup.ps1 missing drive-root preservation regex'

        $installText = Get-Content -LiteralPath $installTaskScript -Raw -Encoding UTF8
        Assert-Contains $installText '$cliVault' 'install-hourly-task.ps1 missing drive-root quote escaping'
    }

    Invoke-Test 'Start-Setup.cmd launches setup.ps1 and exits cleanly on 0' {
        $launcher = Join-Path $repoRoot 'Start-Setup.cmd'
        Assert-True (Test-Path -LiteralPath $launcher -PathType Leaf) 'Start-Setup.cmd missing'
        $prevNoPause = $env:OBSIDIAN_TOOLS_NO_PAUSE
        $prevLauncher = $env:OBSIDIAN_TEST_LAUNCHER
        try {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = '1'
            $env:OBSIDIAN_TEST_LAUNCHER = $launcher
            $out = ('0' | & cmd.exe /d /c 'call "%OBSIDIAN_TEST_LAUNCHER%"' 2>&1) | Out-String
            $code = $LASTEXITCODE
        } finally {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = $prevNoPause
            $env:OBSIDIAN_TEST_LAUNCHER = $prevLauncher
        }
        Assert-True ($code -eq 0) "Expected exit 0, got $code. Output:`n$out"
        Assert-Contains $out '=== Obsidian Tools for Windows ==='
    }

    Invoke-Test 'Start-Setup.cmd works from path with spaces, [brackets], and &' {
        $specialDir = Join-Path $tempRoot 'obs [test] & launch'
        New-Item -ItemType Directory -Force -Path $specialDir | Out-Null
        Copy-Item -LiteralPath (Join-Path $repoRoot 'Start-Setup.cmd') -Destination (Join-Path $specialDir 'Start-Setup.cmd')
        Copy-Item -LiteralPath $setupScript -Destination (Join-Path $specialDir 'setup.ps1')
        $launcher = Join-Path $specialDir 'Start-Setup.cmd'
        $prevNoPause = $env:OBSIDIAN_TOOLS_NO_PAUSE
        $prevLauncher = $env:OBSIDIAN_TEST_LAUNCHER
        try {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = '1'
            $env:OBSIDIAN_TEST_LAUNCHER = $launcher
            $out = ('0' | & cmd.exe /d /c 'call "%OBSIDIAN_TEST_LAUNCHER%"' 2>&1) | Out-String
            $code = $LASTEXITCODE
        } finally {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = $prevNoPause
            $env:OBSIDIAN_TEST_LAUNCHER = $prevLauncher
        }
        Assert-True ($code -eq 0) "Expected exit 0, got $code. Output:`n$out"
        Assert-Contains $out '=== Obsidian Tools for Windows ==='
    }

    Invoke-Test 'Start-Setup.cmd exits 1 with extract message when setup.ps1 is missing' {
        $emptyDir = Join-Path $tempRoot 'only-launcher'
        New-Item -ItemType Directory -Force -Path $emptyDir | Out-Null
        Copy-Item -LiteralPath (Join-Path $repoRoot 'Start-Setup.cmd') -Destination (Join-Path $emptyDir 'Start-Setup.cmd')
        $launcher = Join-Path $emptyDir 'Start-Setup.cmd'
        $prevNoPause = $env:OBSIDIAN_TOOLS_NO_PAUSE
        $prevLauncher = $env:OBSIDIAN_TEST_LAUNCHER
        try {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = '1'
            $env:OBSIDIAN_TEST_LAUNCHER = $launcher
            $out = (& cmd.exe /d /c 'call "%OBSIDIAN_TEST_LAUNCHER%"' 2>&1) | Out-String
            $code = $LASTEXITCODE
        } finally {
            $env:OBSIDIAN_TOOLS_NO_PAUSE = $prevNoPause
            $env:OBSIDIAN_TEST_LAUNCHER = $prevLauncher
        }
        Assert-True ($code -eq 1) "Expected exit 1, got $code. Output:`n$out"
        Assert-Contains $out 'setup.ps1 was not found'
    }

    # ------------------------------------------------------------
    # 5. Expanded coverage: empty output, -WhatIf installers, VaultHealth checks #4-#9
    # ------------------------------------------------------------
    Invoke-Test 'VaultHealth: warns only for files above MaxFileSizeMB' {
        $vault = Join-Path $tempRoot 'vault-file-size-threshold'
        Write-Utf8NoBom (Join-Path $vault 'small.txt') ('x' * 32)
        Write-Utf8NoBom (Join-Path $vault 'large.bin') ('x' * ((1MB) + 1))

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @(
            '-VaultPath', $vault,
            '-MaxFileSizeMB', '1',
            '-SkipLinks',
            '-SkipOrphans'
        )
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[WARN] Large files (>1 MB): 1'
        Assert-Contains $res.Output 'large.bin'
        Assert-True ($res.Output.IndexOf('small.txt', [System.StringComparison]::Ordinal) -lt 0) 'File below the threshold was reported as large.'
    }

    Invoke-Test 'ConvertToMarkdown: fails and cleans up when markitdown writes 0-byte file' {
        $fakeBin = Join-Path $tempRoot 'fake-empty-bin'
        $workDir = Join-Path $tempRoot 'docs-empty'
        New-Item -ItemType Directory -Force -Path $fakeBin | Out-Null
        New-Item -ItemType Directory -Force -Path $workDir | Out-Null

        $shim = @'
@echo off
type nul > "%~3"
exit /b 0
'@
        Write-Utf8NoBom (Join-Path $fakeBin 'markitdown.cmd') $shim
        $inputFile = Join-Path $workDir 'empty.pdf'
        Write-Utf8NoBom $inputFile 'fake-pdf'

        $newPath = "$fakeBin;$env:PATH"
        $res = Invoke-PsScript -ScriptPath $convertScript -Arguments @('-InputPath', $inputFile, '-NoPopup') -EnvOverrides @{ PATH = $newPath }
        Assert-True ($res.ExitCode -eq 1) "Expected exit 1 on 0-byte output, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output 'empty file'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $workDir 'empty.md'))) '0-byte output empty.md was not cleaned up!'
    }

    Invoke-Test 'Installers & uninstallers support -WhatIf safely' {
        $r1 = Invoke-PsScript -ScriptPath $installMenuScript -Arguments @('-WhatIf')
        Assert-True ($r1.ExitCode -eq 0) "install-context-menu -WhatIf failed: $($r1.Output)"
        $r2 = Invoke-PsScript -ScriptPath $uninstallMenuScript -Arguments @('-WhatIf')
        Assert-True ($r2.ExitCode -eq 0) "uninstall-context-menu -WhatIf failed: $($r2.Output)"
        $r3 = Invoke-PsScript -ScriptPath $uninstallTaskScript -Arguments @('-TaskName', 'NonExistentTestTask', '-WhatIf')
        Assert-True ($r3.ExitCode -eq 0) "uninstall-hourly-task -WhatIf failed: $($r3.Output)"
    }

    if ($hasGit) {
        Invoke-Test 'install-hourly-task supports -WhatIf and rejects invalid -Branch' {
            $repo = Join-Path $tempRoot 'task-test-repo'
            New-Item -ItemType Directory -Force -Path $repo | Out-Null
            [void](Invoke-TestGit @('-C', $repo, 'init', '-b', 'main'))
            [void](Invoke-TestGit @('-C', $repo, 'remote', 'add', 'origin', 'https://example.com/test.git'))
            Write-Utf8NoBom (Join-Path $repo '.gitignore') '.obsidian/'

            $rOk = Invoke-PsScript -ScriptPath $installTaskScript -Arguments @('-VaultPath', $repo, '-TaskName', 'TestWhatIfTask', '-WhatIf')
            Assert-True ($rOk.ExitCode -eq 0) "install-hourly-task -WhatIf failed: $($rOk.Output)"
            Assert-Contains $rOk.Output 'What if:'

            $rBad = Invoke-PsScript -ScriptPath $installTaskScript -Arguments @('-VaultPath', $repo, '-Branch', 'main" -BadArg x')
            Assert-True ($rBad.ExitCode -ne 0) 'Expected invalid -Branch to fail'
            Assert-Contains $rBad.Output 'Invalid branch name'
        }
    }

    Invoke-Test 'VaultHealth: checks large files, backup ZIP, required files, corrupt .git, and skip flags' {
        $vault = Join-Path $tempRoot 'vault-extra'
        $backupDir = Join-Path $tempRoot 'vault-backups'
        New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
        New-Item -ItemType Directory -Force -Path (Join-Path $vault '.git') | Out-Null
        Write-Utf8NoBom (Join-Path $vault 'Home.md') 'See [[Missing]].'
        Write-Utf8NoBom (Join-Path $vault 'big.bin') ('x' * 2048)
        Write-Utf8NoBom (Join-Path $backupDir 'backup-test.zip') 'zip'

        $res = Invoke-PsScript -ScriptPath $vaultCheckScript -Arguments @(
            '-VaultPath', $vault,
            '-MaxFileSizeMB', '0',
            '-BackupDir', $backupDir,
            '-RequiredFiles', 'Home.md',
            '-SkipLinks',
            '-SkipOrphans'
        )
        Assert-True ($res.ExitCode -eq 0) "Expected exit 0, got $($res.ExitCode): $($res.Output)"
        Assert-Contains $res.Output '[WARN] Large files (>0 MB): 2'
        Assert-Contains $res.Output '[PASS] Latest backup ZIP: backup-test.zip'
        Assert-Contains $res.Output '[PASS] Required files: 1/1 present'
        Assert-Contains $res.Output 'not a valid Git working tree'
        Assert-True ($res.Output.IndexOf('NativeCommandError', [System.StringComparison]::Ordinal) -lt 0) 'Raw NativeCommandError leaked!'
    }
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ''
Write-Host "=== Test Summary: $passed passed, $failed failed ==="
if ($failed -gt 0) { exit 1 }
exit 0
