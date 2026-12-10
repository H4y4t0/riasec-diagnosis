[CmdletBinding()]
param()
# Dependency-free regression tests for the autonomous runner (T-000-BLOCK-001 recurrence prevention).
# Uses temporary Git repositories and a fake `gh` (autonomous/tests/fake-gh/gh.ps1) injected as a
# PowerShell function, which takes precedence over any real gh executable on every OS.
# Never touches the real repository's worktree or GitHub.
#   pwsh -NoProfile -File autonomous/tests/run-tests.ps1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$autonomousDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$repoRoot = (Resolve-Path (Join-Path $autonomousDir '..')).Path
. (Join-Path $autonomousDir 'lib/AutonomousCommon.ps1')

$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("mu-autonomous-tests-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$fakeGh = Join-Path $PSScriptRoot 'fake-gh/gh.ps1'
function global:gh { & $fakeGh @args }
$env:FAKE_GH_LOG = Join-Path $tempRoot 'fake-gh.log'
$env:GIT_TERMINAL_PROMPT = '0'

$results = [System.Collections.Generic.List[object]]::new()
function Test-Case([string]$Name, [scriptblock]$Body) {
    try {
        & $Body
        $results.Add([pscustomobject]@{ Name = $Name; Passed = $true; Message = '' })
        Write-Host "PASS  $Name" -ForegroundColor Green
    } catch {
        $results.Add([pscustomobject]@{ Name = $Name; Passed = $false; Message = $_.Exception.Message })
        Write-Host "FAIL  $Name`n      $($_.Exception.Message)" -ForegroundColor Red
    }
}
function Assert-Equal($Expected, $Actual, [string]$Message) {
    if ($Expected -ne $Actual) { throw "$Message (expected '$Expected', actual '$Actual')" }
}
function Assert-True([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Invoke-TestGit([string]$Repo, [string[]]$GitArgs) {
    $out = & git -C $Repo @GitArgs 2>&1
    if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed: $(($out | Out-String).Trim())" }
    return (($out | ForEach-Object { [string]$_ }) -join "`n").Trim()
}
function Set-TestFile([string]$Repo, [string]$RelPath, [string]$Content) {
    $full = Join-Path $Repo $RelPath
    New-Item -ItemType Directory -Force -Path (Split-Path $full -Parent) | Out-Null
    Set-Content -LiteralPath $full -Value $Content -Encoding utf8
}
# Child pwsh processes get the same fake `gh` function before running a guard script.
function Invoke-ScriptWithFakeGh([string]$ScriptPath, [string]$ArgText = '') {
    $argText = $ArgText   # literal parameter text, e.g. "-PullRequestNumber 1"
    $command = "function global:gh { & '$($fakeGh -replace "'", "''")' @args }; try { & '$($ScriptPath -replace "'", "''")' $argText; exit `$LASTEXITCODE } catch { Write-Output `$_.Exception.Message; exit 1 }"
    $out = & pwsh -NoProfile -NonInteractive -Command $command 2>&1
    return [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = (($out | ForEach-Object { [string]$_ }) -join "`n") }
}
function Get-GhCalls { if (Test-Path $env:FAKE_GH_LOG) { return @(Get-Content $env:FAKE_GH_LOG) } else { return @() } }

# Bare origin + clone with a baseline on main and an empty commit on autonomous/bootstrap-ci,
# mirroring the state at the time of T-000-BLOCK-001.
function New-TestRepo([string]$Name, [switch]$WithAutonomousScripts) {
    $origin = Join-Path $tempRoot "$Name-origin.git"
    $repo = Join-Path $tempRoot $Name
    Invoke-TestGit $tempRoot @('init', '--quiet', '--bare', '-b', 'main', $origin) | Out-Null
    Invoke-TestGit $tempRoot @('init', '--quiet', '-b', 'main', $repo) | Out-Null
    foreach ($kv in @(@('user.name', 'test'), @('user.email', 'test@example.invalid'), @('core.autocrlf', 'false'), @('commit.gpgsign', 'false'))) {
        Invoke-TestGit $repo @('config', $kv[0], $kv[1]) | Out-Null
    }
    Copy-Item (Join-Path $repoRoot '.gitignore') (Join-Path $repo '.gitignore')
    foreach ($rec in 'PROGRESS', 'TASKS', 'BLOCKERS', 'DECISIONS', 'DAILY_REPORT') { Set-TestFile $repo ".autonomous-dev/$rec.md" "# $rec" }
    Set-TestFile $repo '.autonomous-dev/logs/README.md' 'logs'
    Set-TestFile $repo 'docs/a.md' 'doc'
    if ($WithAutonomousScripts) {
        New-Item -ItemType Directory -Force -Path (Join-Path $repo 'autonomous/lib') | Out-Null
        Copy-Item (Join-Path $autonomousDir '*.ps1') (Join-Path $repo 'autonomous')
        Copy-Item (Join-Path $autonomousDir 'config.psd1') (Join-Path $repo 'autonomous')
        Copy-Item (Join-Path $autonomousDir 'lib/AutonomousCommon.ps1') (Join-Path $repo 'autonomous/lib')
    }
    Invoke-TestGit $repo @('add', '-A') | Out-Null
    Invoke-TestGit $repo @('commit', '--quiet', '-m', 'baseline') | Out-Null
    Invoke-TestGit $repo @('remote', 'add', 'origin', $origin) | Out-Null
    Invoke-TestGit $repo @('push', '--quiet', 'origin', 'main') | Out-Null
    Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
    Invoke-TestGit $repo @('switch', '--quiet', '-c', 'autonomous/bootstrap-ci') | Out-Null
    Invoke-TestGit $repo @('commit', '--quiet', '--allow-empty', '-m', 'chore: trigger initial quality check') | Out-Null
    Invoke-TestGit $repo @('push', '--quiet', 'origin', 'autonomous/bootstrap-ci') | Out-Null
    return $repo
}
function Write-AllRuntimeFiles([string]$Repo, [hashtable]$Config) {
    $paths = Get-AutonomousStatePaths $Repo
    Write-RunState -ProjectRoot $Repo -State 'RUNNING' -Details 'run=1/2' -Config $Config
    Set-RunCounter -ProjectRoot $Repo -Date (Get-Date).Date -Count 1
    Set-RunCounter -ProjectRoot $Repo -Date (Get-Date).Date -Count 2
    Add-RunnerEvent -ProjectRoot $Repo -Message 'test event'
    Set-Content -LiteralPath (Join-Path $paths.LogsDir 'run_20261208_014229.txt') -Value 'log' -Encoding utf8
    Set-Content -LiteralPath $paths.Lock -Value 'PID=1' -Encoding utf8
    Set-Content -LiteralPath $paths.Stop -Value 'stop' -Encoding utf8
    Update-WorktreeOwnership -ProjectRoot $Repo -Before @{} | Out-Null
}

$baseConfig = Get-AutonomousConfig -AutonomousDir $autonomousDir
# Tests must not depend on this PC's config.local.psd1.
$sharedOnly = Import-PowerShellDataFile (Join-Path $autonomousDir 'config.psd1')
foreach ($k in $sharedOnly.Keys) { $baseConfig[$k] = $sharedOnly[$k] }

try {
    # 1. RUN_STATE updated right after start does not break the clean check
    Test-Case '1. Runner start (RUN_STATE/lock/STOP/events written) keeps the worktree CLEAN' {
        $repo = New-TestRepo 'runstate'
        Write-AllRuntimeFiles $repo $baseConfig
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'CLEAN' $c.State "classification after runtime writes: user=$($c.UserChanges -join ',')"
        Assert-Equal '' (Invoke-TestGit $repo @('status', '--porcelain', '--untracked-files=all')) 'git status must be empty for publish/merge guards'
        Assert-True (Test-Path (Join-Path $repo '.autonomous-dev/RUN_STATE.md')) 'RUN_STATE.md should exist'
    }

    Test-Case '1b. A runtime file still tracked in an old clone is classified RUNTIME, not a user change' {
        $repo = New-TestRepo 'oldclone'
        Set-TestFile $repo '.autonomous-dev/RUN_STATE.md' 'old'
        Invoke-TestGit $repo @('add', '-f', '.autonomous-dev/RUN_STATE.md') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'tracked runtime (legacy)') | Out-Null
        Write-RunState -ProjectRoot $repo -State 'WAITING' -Config $baseConfig
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'CLEAN' $c.State 'legacy tracked RUN_STATE must not block'
        Assert-True ($c.Runtime -contains '.autonomous-dev/RUN_STATE.md') 'should be reported as runtime'
    }

    # 2. Local config overrides do not dirty Git
    Test-Case '2. config.local.psd1 overrides StartAt/EndAt/MaxRunsPerDay without dirtying Git' {
        $repo = New-TestRepo 'localconfig' -WithAutonomousScripts
        $dir = Join-Path $repo 'autonomous'
        Set-Content -LiteralPath (Join-Path $dir 'config.local.psd1') -Encoding utf8 -Value "@{ StartAt = '00:00'; EndAt = '23:59'; MaxRunsPerDay = 2 }"
        $cfg = Get-AutonomousConfig -AutonomousDir $dir
        Assert-Equal '00:00' $cfg.StartAt 'StartAt override'
        Assert-Equal '23:59' $cfg.EndAt 'EndAt override'
        Assert-Equal 2 $cfg.MaxRunsPerDay 'MaxRunsPerDay override'
        Assert-Equal 'quality' $cfg.GitHubRequiredCheck 'shared value retained'
        Assert-Equal '09:00' (Import-PowerShellDataFile (Join-Path $dir 'config.psd1')).StartAt 'shared config untouched'
        Assert-Equal 'CLEAN' (Get-WorktreeClassification -ProjectRoot $repo).State 'config.local.psd1 must be ignored'
        Assert-Equal '' (Invoke-TestGit $repo @('status', '--porcelain', '--untracked-files=all')) 'git status must be empty'
    }

    Test-Case '2b. config.local.psd1 cannot override GitHub safety keys or set invalid values' {
        $dir = Join-Path $tempRoot 'cfgsafety'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Copy-Item (Join-Path $autonomousDir 'config.psd1') $dir
        Set-Content -LiteralPath (Join-Path $dir 'config.local.psd1') -Encoding utf8 -Value "@{ GitHubRequiredCheck = 'none' }"
        $threw = $false; try { Get-AutonomousConfig -AutonomousDir $dir | Out-Null } catch { $threw = $_.Exception.Message -match 'cannot be overridden' }
        Assert-True $threw 'GitHubRequiredCheck override must be rejected'
        Set-Content -LiteralPath (Join-Path $dir 'config.local.psd1') -Encoding utf8 -Value "@{ StartAt = '18:00'; EndAt = '09:00' }"
        $threw = $false; try { Get-AutonomousConfig -AutonomousDir $dir | Out-Null } catch { $threw = $true }
        Assert-True $threw 'EndAt earlier than StartAt must be rejected'
        Set-Content -LiteralPath (Join-Path $dir 'config.local.psd1') -Encoding utf8 -Value "@{ MaxRunsPerDay = 0 }"
        $threw = $false; try { Get-AutonomousConfig -AutonomousDir $dir | Out-Null } catch { $threw = $true }
        Assert-True $threw 'MaxRunsPerDay=0 must be rejected'
    }

    # 3. User-edited ordinary files stop safely
    Test-Case '3. A user-edited normal file is USER_CHANGES and branch preparation stops without touching it' {
        $repo = New-TestRepo 'userchange'
        Write-AllRuntimeFiles $repo $baseConfig
        Set-TestFile $repo 'docs/a.md' 'user edit'
        Set-TestFile $repo 'docs/new.md' 'user new file'
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'USER_CHANGES' $c.State 'classification'
        Assert-True (($c.UserChanges -contains 'docs/a.md') -and ($c.UserChanges -contains 'docs/new.md')) "user changes listed: $($c.UserChanges -join ',')"
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-000' -Slug 'git-baseline' -Config $baseConfig -SkipGitHub
        Assert-Equal 'STOP_USER_CHANGES' $r.Result 'prepare result'
        Assert-Equal 'autonomous/bootstrap-ci' (Invoke-TestGit $repo @('branch', '--show-current')) 'branch unchanged'
        Assert-Equal 'user edit' (Get-Content -Raw (Join-Path $repo 'docs/a.md')).Trim() 'user content unchanged'
        Assert-Equal '' (Invoke-TestGit $repo @('stash', 'list')) 'nothing stashed'
        Assert-Equal '' (Invoke-TestGit $repo @('diff', '--cached', '--name-only')) 'nothing staged'
    }

    Test-Case '3b. Record files: autonomous edits are tracked by hash; later user edits and pre-existing user edits stay USER_CHANGES' {
        $repo = New-TestRepo 'ownership'
        Set-TestFile $repo '.autonomous-dev/TASKS.md' 'user edited TASKS before the run'
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        # Simulated Claude run: appends a blocker, touches TASKS and leaves a code file uncommitted.
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'T-000-BLOCK-001' -Encoding utf8
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/TASKS.md') -Value 'claude' -Encoding utf8
        Set-TestFile $repo 'docs/a.md' 'half-finished edit'
        $owned = Update-WorktreeOwnership -ProjectRoot $repo -Before $before
        Assert-True ($owned.Contains('.autonomous-dev/BLOCKERS.md')) 'BLOCKERS change from the run is owned'
        Assert-True (-not $owned.Contains('.autonomous-dev/TASKS.md')) 'TASKS was user-dirty before the run and must not become owned'
        Assert-True ($owned.Contains('docs/a.md')) 'a non-record file changed by the run is owned since T-014'
        Set-TestFile $repo 'docs/a.md' 'doc'                         # human reverts the stray code edit
        Invoke-TestGit $repo @('checkout', '--', '.autonomous-dev/TASKS.md') | Out-Null   # test setup only
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'AUTONOMOUS_RECORDS_ONLY' $c.State "records-only expected; user=$($c.UserChanges -join ',')"
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'user note' -Encoding utf8
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'USER_CHANGES' $c.State 'a user edit after the run must be protected'
        Set-Content -LiteralPath (Get-AutonomousStatePaths $repo).Ownership -Value '{not json' -Encoding utf8
        Assert-Equal 'USER_CHANGES' (Get-WorktreeClassification -ProjectRoot $repo).State 'corrupt manifest must not widen ownership'
    }

    Test-Case '3c. Code/assets left uncommitted on main by a run are AUTONOMOUS_CHANGES and carried into the task branch (T-009-BLOCK-001)' {
        $env:FAKE_GH_MODE = 'verified'
        $repo = New-TestRepo 'strandedwork'
        Invoke-TestGit $repo @('switch', '--quiet', 'main') | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        # Simulated interrupted run: implements on main and records progress, but never commits.
        Set-TestFile $repo 'docs/a.md' 'implemented on main'
        Set-TestFile $repo 'src/new.ts' 'export const x = 1'
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/TASKS.md') -Value 'T-009 IN_PROGRESS' -Encoding utf8
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $c = Get-WorktreeClassification -ProjectRoot $repo
        Assert-Equal 'AUTONOMOUS_CHANGES' $c.State "user=$($c.UserChanges -join ',')"
        Assert-True (($c.AutonomousChanges -contains 'docs/a.md') -and ($c.AutonomousChanges -contains 'src/new.ts')) "changes: $($c.AutonomousChanges -join ',')"
        Assert-True ($c.AutonomousRecords -contains '.autonomous-dev/TASKS.md') 'record still reported as record'
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-009' -Slug 'character-card' -Config $baseConfig -SkipGitHub
        Assert-Equal 'CREATED' $r.Result "prepare: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-009-character-card' (Invoke-TestGit $repo @('branch', '--show-current')) 'moved to the task branch'
        Assert-True ($r.CarriedChanges -contains 'src/new.ts') 'carried change reported'
        Assert-Equal 'implemented on main' (Get-Content -Raw (Join-Path $repo 'docs/a.md')).Trim() 'work preserved'
        Assert-Equal '' (Invoke-TestGit $repo @('stash', 'list')) 'nothing stashed'
        Assert-Equal '' (Invoke-TestGit $repo @('diff', '--cached', '--name-only')) 'nothing staged'
        # A human touching the stranded work afterwards makes it a protected user change again.
        Add-Content -LiteralPath (Join-Path $repo 'src/new.ts') -Value '// user' -Encoding utf8
        Assert-Equal 'USER_CHANGES' (Get-WorktreeClassification -ProjectRoot $repo).State 'later user edit is protected'
    }

    Test-Case '3d. PreToolUse hook blocks edits on main except .autonomous-dev records; allows task branches and fails open' {
        $repo = New-TestRepo 'hook'
        $hook = Join-Path $autonomousDir 'hooks/guard-base-branch-edit.ps1'
        function Invoke-Hook([string]$Json) {
            $out = $Json | & pwsh -NoProfile -NonInteractive -File $hook 2>&1
            return [pscustomobject]@{ Code = $LASTEXITCODE; Text = (($out | ForEach-Object { [string]$_ }) -join ' ') }
        }
        function New-Payload([string]$Path) { return (@{ tool_name = 'Edit'; cwd = $repo; tool_input = @{ file_path = $Path } } | ConvertTo-Json -Compress) }
        Invoke-TestGit $repo @('switch', '--quiet', 'main') | Out-Null
        $r = Invoke-Hook (New-Payload (Join-Path $repo 'docs/a.md'))
        Assert-Equal 2 $r.Code "main edit must be blocked: $($r.Text)"
        Assert-True ($r.Text -match 'prepare-task-branch') 'block message explains the fix'
        Assert-Equal 2 (Invoke-Hook (New-Payload (Join-Path $repo 'src/deep/new/file.ts'))).Code 'new file in a new folder on main is blocked'
        Assert-Equal 2 (Invoke-Hook (New-Payload 'docs/a.md')).Code 'relative path resolved against cwd'
        Assert-Equal 0 (Invoke-Hook (New-Payload (Join-Path $repo '.autonomous-dev/BLOCKERS.md'))).Code 'records may be written on main'
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        Assert-Equal 0 (Invoke-Hook (New-Payload (Join-Path $repo 'docs/a.md'))).Code 'task branch edit allowed'
        Assert-Equal 0 (Invoke-Hook (New-Payload (Join-Path $tempRoot 'outside.txt'))).Code 'outside any repo allowed'
        Assert-Equal 0 (Invoke-Hook '{not json').Code 'malformed input fails open'
    }

    Test-Case '3e. Base branch checked out in another worktree is detected (merge-approved-pr leaves that worktree alone)' {
        $repo = New-TestRepo 'otherworktree'
        Assert-True (-not (Test-BranchCheckedOutElsewhere -ProjectRoot $repo -Branch 'main')) 'main not checked out anywhere yet'
        $second = Join-Path $tempRoot 'otherworktree-second'
        Invoke-TestGit $repo @('worktree', 'add', '--quiet', $second, 'main') | Out-Null
        Assert-True (Test-BranchCheckedOutElsewhere -ProjectRoot $repo -Branch 'main') 'main used by the second worktree'
        Assert-True (-not (Test-BranchCheckedOutElsewhere -ProjectRoot $second -Branch 'main')) 'not "elsewhere" from the worktree that has it'
        Assert-True (-not (Test-BranchCheckedOutElsewhere -ProjectRoot $repo -Branch 'autonomous/bootstrap-ci')) 'current branch of this worktree is not elsewhere'
    }

    # 4. RUN_COUNTER and logs
    Test-Case '4. Repeated RUN_COUNTER updates, logs and the ownership manifest never make the tree dirty' {
        $repo = New-TestRepo 'counter'
        for ($i = 0; $i -lt 5; $i++) {
            Set-RunCounter -ProjectRoot $repo -Date (Get-Date).Date -Count $i
            Set-Content -LiteralPath (Join-Path $repo ".autonomous-dev/logs/run_$i.txt") -Value "log $i" -Encoding utf8
            Update-WorktreeOwnership -ProjectRoot $repo -Before (Get-WorktreeSnapshot -ProjectRoot $repo) | Out-Null
        }
        Set-Content -LiteralPath (Join-Path $repo '.autonomous-dev/logs/claude-debug.json') -Value '{}' -Encoding utf8
        Assert-Equal 'CLEAN' (Get-WorktreeClassification -ProjectRoot $repo).State 'classification'
        Assert-Equal '' (Invoke-TestGit $repo @('status', '--porcelain', '--untracked-files=all')) 'git status'
        Assert-True (Test-RuntimePath '.autonomous-dev/logs/run_1.txt') 'logs are runtime'
        Assert-True (-not (Test-RuntimePath '.autonomous-dev/logs/README.md')) 'logs/README.md stays tracked'
    }

    # 5. bootstrap-ci -> T-000
    Test-Case '5. From autonomous/bootstrap-ci (no PR) T-000 branch is created from origin/main; bootstrap-ci untouched; records carried' {
        $env:FAKE_GH_MODE = 'verified'
        $repo = New-TestRepo 'bootstrap'
        Write-AllRuntimeFiles $repo $baseConfig
        Remove-Item -LiteralPath (Get-AutonomousStatePaths $repo).Stop
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'T-000-BLOCK-001 (autonomous record)' -Encoding utf8
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $bootstrapSha = Invoke-TestGit $repo @('rev-parse', 'autonomous/bootstrap-ci')
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-000' -Slug 'git-baseline' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-000-git-baseline' (Invoke-TestGit $repo @('branch', '--show-current')) 'current branch'
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'based on origin/main, not bootstrap-ci'
        Assert-Equal $bootstrapSha (Invoke-TestGit $repo @('rev-parse', 'autonomous/bootstrap-ci')) 'bootstrap-ci not modified or deleted'
        Assert-Equal 'VERIFIED' $r.MainProtection 'protection reported'
        Assert-True ($r.CarriedRecords -contains '.autonomous-dev/BLOCKERS.md') 'record carried'
        Assert-True ((Get-Content -Raw (Join-Path $repo '.autonomous-dev/BLOCKERS.md')) -match 'T-000-BLOCK-001') 'record content preserved'
        $upstream = & git -C $repo rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>$null
        Assert-True ($LASTEXITCODE -ne 0) "new branch must not track origin/main (upstream=$upstream)"
        $again = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-000' -Slug 'git-baseline' -Config $baseConfig
        Assert-Equal 'RESUMED' $again.Result 'second call resumes instead of duplicating'
        Assert-True (-not ((Get-GhCalls) -match '^pr (create|merge)|^api .*-X|--method')) 'no mutating gh calls'
    }

    Test-Case '5b. An existing remote task branch is resumed (tracked), never recreated' {
        $env:FAKE_GH_MODE = 'verified'
        $repo = New-TestRepo 'resume'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', 'autonomous/T-001-review', 'origin/main') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '--allow-empty', '-m', 'wip') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'autonomous/T-001-review') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        Invoke-TestGit $repo @('branch', '--quiet', '-D', 'autonomous/T-001-review') | Out-Null   # test setup: simulate a fresh clone
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-001' -Slug 'other-slug' -Config $baseConfig
        Assert-Equal 'RESUMED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-001-review' (Invoke-TestGit $repo @('branch', '--show-current')) 'resumed existing branch name'
    }

    # 5c/5d. A squash-merged task branch is retired, never resumed (T-022-BLOCK-001)
    function New-SquashMergedTaskBranch([string]$Repo, [string]$Branch) {
        Invoke-TestGit $Repo @('switch', '--quiet', '-c', $Branch, 'origin/main') | Out-Null
        Set-TestFile $Repo 'src/part1.txt' 'part1'
        Invoke-TestGit $Repo @('add', '-A') | Out-Null
        Invoke-TestGit $Repo @('commit', '--quiet', '-m', 'part1') | Out-Null
        Invoke-TestGit $Repo @('push', '--quiet', 'origin', $Branch) | Out-Null
        $head = Invoke-TestGit $Repo @('rev-parse', 'HEAD')
        # simulate the squash merge on GitHub: same content, different commit on main
        Invoke-TestGit $Repo @('switch', '--quiet', 'main') | Out-Null
        Set-TestFile $Repo 'src/part1.txt' 'part1'
        Invoke-TestGit $Repo @('add', '-A') | Out-Null
        Invoke-TestGit $Repo @('commit', '--quiet', '-m', 'part1 (#27)') | Out-Null
        Invoke-TestGit $Repo @('push', '--quiet', 'origin', 'main') | Out-Null
        Invoke-TestGit $Repo @('fetch', '--quiet', 'origin') | Out-Null
        $env:FAKE_GH_MERGED = "$Branch=$head"
        return $head
    }

    Test-Case '5c. Retired branch rebased onto main with a new local commit: new branch from origin/main, commit replayed, old branch untouched' {
        $env:FAKE_GH_MODE = 'verified'
        $repo = New-TestRepo 'retired-rebased'
        $old = 'autonomous/T-022-result-content-02'
        $remoteHead = New-SquashMergedTaskBranch $repo $old
        Invoke-TestGit $repo @('switch', '--quiet', '-C', $old, 'origin/main') | Out-Null   # test setup: the runner's local rebase onto main
        Set-TestFile $repo 'src/part3.txt' 'part3'
        Invoke-TestGit $repo @('add', '-A') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'part3') | Out-Null
        $oldLocal = Invoke-TestGit $repo @('rev-parse', $old)
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-022' -Slug 'result-content-03' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-022-result-content-03' (Invoke-TestGit $repo @('branch', '--show-current')) 'new branch'
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD~1')) 'based on origin/main'
        Assert-Equal 1 @($r.CarriedCommits).Count 'only the unmerged commit is replayed'
        Assert-Equal 'part3' (Get-Content -Raw (Join-Path $repo 'src/part3.txt')).Trim() 'part3 content'
        Assert-Equal $oldLocal (Invoke-TestGit $repo @('rev-parse', $old)) 'retired local branch not modified'
        Assert-Equal $remoteHead (Invoke-TestGit $repo @('rev-parse', "origin/$old")) 'retired remote branch not modified'
        Assert-True (-not ((Get-GhCalls) -match '^pr (create|merge)|^api .*-X|--method')) 'no mutating gh calls'
    }

    Test-Case '5d. Retired branch continued on its merged head with the same slug: numbered branch name, only new commit replayed' {
        $env:FAKE_GH_MODE = 'verified'
        $repo = New-TestRepo 'retired-continued'
        $old = 'autonomous/T-022-result-content'
        New-SquashMergedTaskBranch $repo $old | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Set-TestFile $repo 'src/part2.txt' 'part2'
        Invoke-TestGit $repo @('add', '-A') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'part2') | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-022' -Slug 'result-content' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-022-result-content-2' (Invoke-TestGit $repo @('branch', '--show-current')) 'numbered name avoids the retired one'
        Assert-Equal 1 @($r.CarriedCommits).Count 'merged part1 is not replayed'
        Assert-True (Test-Path (Join-Path $repo 'src/part2.txt')) 'part2 replayed'
        $again = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-022' -Slug 'result-content' -Config $baseConfig
        Assert-Equal 'RESUMED' $again.Result "the new branch is resumed on the next run: $($again.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-022-result-content-2' $again.Branch 'resumed branch'
        $env:FAKE_GH_MERGED = ''
    }

    # 5e/5f. main checked out in another worktree (T-028)
    function Move-TestOriginMain([string]$Repo, [string]$Label) {
        # test setup: someone else merged into main on GitHub (bare test origin only)
        $prev = Invoke-TestGit $Repo @('branch', '--show-current')
        Invoke-TestGit $Repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Invoke-TestGit $Repo @('commit', '--quiet', '--allow-empty', '-m', $Label) | Out-Null
        Invoke-TestGit $Repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $Repo @('switch', '--quiet', $prev) | Out-Null
        Invoke-TestGit $Repo @('fetch', '--quiet', 'origin') | Out-Null
    }

    Test-Case '5e. main checked out in another worktree: local main is left alone and the branch is created from origin/main' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'mainelsewhere'
        $second = Join-Path $tempRoot 'mainelsewhere-runner'
        Invoke-TestGit $repo @('worktree', 'add', '--quiet', $second, 'main') | Out-Null
        Move-TestOriginMain $repo 'merged elsewhere'
        $localMain = Invoke-TestGit $repo @('rev-parse', 'main')
        Assert-True ($localMain -ne (Invoke-TestGit $repo @('rev-parse', 'origin/main'))) 'setup: local main is behind origin/main'
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-028' -Slug 'prepare-branch-recovery' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'HEAD is origin/main'
        Assert-Equal $localMain (Invoke-TestGit $repo @('rev-parse', 'main')) 'local main not moved'
        Assert-Equal 'main' (Invoke-TestGit $second @('branch', '--show-current')) 'other worktree still on main'
    }

    Test-Case '5f. A truly diverged local main that no other worktree uses still stops with STOP_BASE_DIVERGED' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'diverged'
        Invoke-TestGit $repo @('switch', '--quiet', 'main') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '--allow-empty', '-m', 'local only') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        Move-TestOriginMain $repo 'remote only'
        $localMain = Invoke-TestGit $repo @('rev-parse', 'main')
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-028' -Slug 'prepare-branch-recovery' -Config $baseConfig
        Assert-Equal 'STOP_BASE_DIVERGED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/bootstrap-ci' (Invoke-TestGit $repo @('branch', '--show-current')) 'branch unchanged'
        Assert-Equal $localMain (Invoke-TestGit $repo @('rev-parse', 'main')) 'local main not rewritten'
    }

    # 5g-5k. Stale task branch (behind origin/main, no commits of its own) and carried records (T-028, T-011-BLOCK-001)
    function New-StaleTaskBranch([string]$Repo, [string]$Branch, [switch]$Push) {
        Invoke-TestGit $Repo @('switch', '--quiet', '-c', $Branch, 'origin/main') | Out-Null
        if ($Push) { Invoke-TestGit $Repo @('push', '--quiet', 'origin', $Branch) | Out-Null }
        Move-TestOriginMain $Repo 'later merge on main'
        return Invoke-TestGit $Repo @('rev-parse', $Branch)
    }

    Test-Case '5g. A stale task branch (local and remote behind origin/main, 0 own commits) is not resumed; new branch from origin/main; old refs untouched' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'stale'
        $old = 'autonomous/T-011-quality-verification'
        $oldSha = New-StaleTaskBranch $repo $old -Push
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal 'autonomous/T-011-quality-a11y-privacy' (Invoke-TestGit $repo @('branch', '--show-current')) 'new branch'
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'HEAD is origin/main'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', $old)) 'old local branch unchanged'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', "origin/$old")) 'old remote branch unchanged'
        $again = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'RESUMED' $again.Result "a branch exactly at origin/main is resumed: $($again.Messages -join ' | ')"
    }

    Test-Case '5h. Stale branch with the same slug: the new branch gets a numbered name' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'stale-samename'
        $old = 'autonomous/T-011-quality-verification'
        $oldSha = New-StaleTaskBranch $repo $old
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-verification' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal "$old-2" (Invoke-TestGit $repo @('branch', '--show-current')) 'numbered name'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', $old)) 'old local branch unchanged'
    }

    Test-Case '5i. A task branch with its own commit (local or remote) behind origin/main is rebuilt with that commit, never lost' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'stale-remote-ahead'
        $old = 'autonomous/T-011-quality-verification'
        New-StaleTaskBranch $repo $old | Out-Null
        # remote has a commit the stale local ref does not
        Set-TestFile $repo 'src/remote-work.txt' 'remote work'
        Invoke-TestGit $repo @('add', '-A') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'work only on remote') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', $old) | Out-Null
        $remoteSha = Invoke-TestGit $repo @('rev-parse', 'HEAD')
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'HEAD~1') | Out-Null
        Invoke-TestGit $repo @('branch', '--quiet', '-f', $old, 'HEAD') | Out-Null   # test setup: local ref behind its remote
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal "$old-2" (Invoke-TestGit $repo @('branch', '--show-current')) 'rebuilt branch'
        Assert-True (Test-Path (Join-Path $repo 'src/remote-work.txt')) 'remote-only commit replayed'
        Assert-Equal $remoteSha (Invoke-TestGit $repo @('rev-parse', "origin/$old")) 'remote branch unchanged'

        $repo2 = New-TestRepo 'stale-local-ahead'
        New-StaleTaskBranch $repo2 $old | Out-Null
        Set-TestFile $repo2 'src/local-work.txt' 'local work'
        Invoke-TestGit $repo2 @('add', '-A') | Out-Null
        Invoke-TestGit $repo2 @('commit', '--quiet', '-m', 'local work') | Out-Null
        $localSha = Invoke-TestGit $repo2 @('rev-parse', 'HEAD')
        $r2 = Invoke-PrepareTaskBranch -ProjectRoot $repo2 -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r2.Result "prepare result: $($r2.Messages -join ' | ')"
        Assert-True (Test-Path (Join-Path $repo2 'src/local-work.txt')) 'local commit replayed'
        Assert-Equal $localSha (Invoke-TestGit $repo2 @('rev-parse', $old)) 'old local branch unchanged'
        Assert-Equal (Invoke-TestGit $repo2 @('rev-parse', 'origin/main')) (Invoke-TestGit $repo2 @('rev-parse', 'HEAD~1')) 'rebuilt on origin/main'

        # diverged local and remote: stop, change nothing
        $repo3 = New-TestRepo 'diverged-task-branch'
        Invoke-TestGit $repo3 @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Set-TestFile $repo3 'src/a.txt' 'a'; Invoke-TestGit $repo3 @('add', '-A') | Out-Null; Invoke-TestGit $repo3 @('commit', '--quiet', '-m', 'a') | Out-Null
        Invoke-TestGit $repo3 @('push', '--quiet', 'origin', $old) | Out-Null
        Invoke-TestGit $repo3 @('switch', '--quiet', '--detach', 'HEAD~1') | Out-Null
        Set-TestFile $repo3 'src/b.txt' 'b'; Invoke-TestGit $repo3 @('add', '-A') | Out-Null; Invoke-TestGit $repo3 @('commit', '--quiet', '-m', 'b') | Out-Null
        Invoke-TestGit $repo3 @('branch', '--quiet', '-f', $old, 'HEAD') | Out-Null   # test setup: local and remote diverge
        Invoke-TestGit $repo3 @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        $r3 = Invoke-PrepareTaskBranch -ProjectRoot $repo3 -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'STOP_BRANCH_DIVERGED' $r3.Result "prepare result: $($r3.Messages -join ' | ')"
        Assert-Equal 'autonomous/bootstrap-ci' (Invoke-TestGit $repo3 @('branch', '--show-current')) 'branch unchanged'
    }

    Test-Case '5j. An owned record edited on a stale branch, also changed on origin/main, is merged 3-way into the new branch and stays autonomous' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'carry-merge'
        Set-TestFile $repo '.autonomous-dev/BLOCKERS.md' "# BLOCKERS`n`n## Active`n- none`n`n## History`n- old`n"
        Invoke-TestGit $repo @('add', '-A') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'blockers layout') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $old = 'autonomous/T-011-quality-verification'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        # main moves on and edits the top of BLOCKERS.md
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestFile $repo '.autonomous-dev/BLOCKERS.md' "# BLOCKERS (updated on main)`n`n## Active`n- none`n`n## History`n- old`n"
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main edits blockers') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        # an autonomous run records a blocker at the bottom (owned, uncommitted)
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-TestFile $repo '.autonomous-dev/BLOCKERS.md' "# BLOCKERS`n`n## Active`n- none`n`n## History`n- old`n- T-011-BLOCK-001`n"
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $oldSha = Invoke-TestGit $repo @('rev-parse', $old)
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'HEAD is origin/main'
        $text = Get-Content -Raw (Join-Path $repo '.autonomous-dev/BLOCKERS.md')
        Assert-True ($text -match 'updated on main' -and $text -match 'T-011-BLOCK-001') "both changes kept: $text"
        Assert-True (@($r.MergedCarried) -contains '.autonomous-dev/BLOCKERS.md') 'reported as merged'
        Assert-Equal 'AUTONOMOUS_RECORDS_ONLY' (Get-WorktreeClassification -ProjectRoot $repo).State 'merged record stays autonomous'
        Assert-True (@(Get-ChildItem -Recurse -Force -File (Join-Path $repo '.autonomous-dev/logs') -Filter 'BLOCKERS.md').Count -ge 1) 'working copy backed up under logs'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', $old)) 'old branch unchanged'
    }

    Test-Case '5k. A conflicting owned non-record file stops with STOP_SWITCH_FAILED and leaves branch and file untouched' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'carry-conflict'
        $old = 'autonomous/T-011-quality-verification'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestFile $repo 'docs/a.md' 'doc from main'
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main edits doc') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-TestFile $repo 'docs/a.md' 'doc from the run'
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $hash = Get-WorktreeFileHash $repo 'docs/a.md'
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'STOP_SWITCH_FAILED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal $old (Invoke-TestGit $repo @('branch', '--show-current')) 'still on the old branch'
        Assert-Equal $hash (Get-WorktreeFileHash $repo 'docs/a.md') 'file untouched'
        Assert-Equal 'AUTONOMOUS_CHANGES' (Get-WorktreeClassification -ProjectRoot $repo).State 'still owned'
    }

    Test-Case '5l. Records appended at the same place on both sides (the real T-011-BLOCK-001 case) keep both entries' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'carry-union'
        $old = 'autonomous/T-011-quality-verification'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestFile $repo '.autonomous-dev/BLOCKERS.md' "# BLOCKERS`n`n### T-022-BLOCK-001`n- CLOSED`n"
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main appends a blocker') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-TestFile $repo '.autonomous-dev/BLOCKERS.md' "# BLOCKERS`n`n### T-011-BLOCK-001`n- OPEN`n"
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        $text = Get-Content -Raw (Join-Path $repo '.autonomous-dev/BLOCKERS.md')
        Assert-True ($text -match 'T-011-BLOCK-001' -and $text -match 'T-022-BLOCK-001' -and $text -notmatch '<<<<<<<|>>>>>>>') "both kept, no markers: $text"
        Assert-Equal 'AUTONOMOUS_RECORDS_ONLY' (Get-WorktreeClassification -ProjectRoot $repo).State 'merged record stays autonomous'
    }

    # 5m-5q. Rebuilding a task branch that main moved past, and safe record merges (T-030, 2026-12-10 stall)
    function Set-TestText([string]$Repo, [string]$RelPath, [string]$Content) {
        $full = Join-Path $Repo $RelPath
        New-Item -ItemType Directory -Force -Path (Split-Path $full -Parent) | Out-Null
        [IO.File]::WriteAllText($full, $Content, [Text.UTF8Encoding]::new($false))
    }
    function New-BehindTaskBranch([string]$Repo, [string]$Branch, [string]$MainRecord, [string]$BranchRecord) {
        Invoke-TestGit $Repo @('switch', '--quiet', '-c', $Branch, 'origin/main') | Out-Null
        Set-TestFile $Repo 'src/feature.txt' 'feature'
        if ($BranchRecord) { Set-TestText $Repo '.autonomous-dev/DAILY_REPORT.md' $BranchRecord }
        Invoke-TestGit $Repo @('add', '-A') | Out-Null
        Invoke-TestGit $Repo @('commit', '--quiet', '-m', 'task work') | Out-Null
        Invoke-TestGit $Repo @('push', '--quiet', 'origin', $Branch) | Out-Null
        Invoke-TestGit $Repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        if ($MainRecord) { Set-TestText $Repo '.autonomous-dev/DAILY_REPORT.md' $MainRecord } else { Set-TestFile $Repo 'src/other.txt' 'other' }
        Invoke-TestGit $Repo @('add', '-A') | Out-Null
        Invoke-TestGit $Repo @('commit', '--quiet', '-m', 'another task merged on main') | Out-Null
        Invoke-TestGit $Repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $Repo @('switch', '--quiet', $Branch) | Out-Null
        Invoke-TestGit $Repo @('fetch', '--quiet', 'origin') | Out-Null
        return Invoke-TestGit $Repo @('rev-parse', $Branch)
    }

    Test-Case '5m. A task branch behind origin/main is rebuilt as -2 (commits replayed), the old one is superseded, never resumed, and its open PR is closed by publish' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''; $env:FAKE_GH_OPEN = 'autonomous/T-011-quality-a11y-privacy=36'
        $repo = New-TestRepo 'rebuild'
        $old = 'autonomous/T-011-quality-a11y-privacy'
        $oldSha = New-BehindTaskBranch $repo $old '' ''
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal "$old-2" (Invoke-TestGit $repo @('branch', '--show-current')) 'rebuilt name'
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $repo @('rev-parse', 'HEAD~1')) 'based on current origin/main'
        Assert-True ((Test-Path (Join-Path $repo 'src/feature.txt')) -and (Test-Path (Join-Path $repo 'src/other.txt'))) 'task work and main work both present'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', $old)) 'old local branch unchanged'
        Assert-Equal $oldSha (Invoke-TestGit $repo @('rev-parse', "origin/$old")) 'old remote branch unchanged'
        Assert-Equal $old $r.Superseded 'superseded reported'
        Assert-Equal 1 @((Invoke-TestGit $repo @('worktree', 'list')) -split "`n").Count 'temporary worktree removed'
        $again = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'RESUMED' $again.Result "rebuilt branch is resumed next time (old one retired): $($again.Messages -join ' | ')"
        Assert-Equal "$old-2" $again.Branch 'resumed branch'
        Push-Location $repo
        try { $closed = @(Close-SupersededPullRequest -Branch "$old-2" -BaseBranch 'main' -NewNumber 40) } finally { Pop-Location }
        Assert-Equal 36 ($closed | Select-Object -First 1) 'old PR closed as superseded'
        Assert-True (@(Get-GhCalls) -match '^pr close 36 --comment Superseded by #40').Count -ge 1 'close call with comment'
        Assert-True (-not ((Get-GhCalls) -match '--delete-branch|^api .*-X DELETE|push --force')) 'no branch deletion or force push'
        $env:FAKE_GH_OPEN = ''
    }

    Test-Case '5n. Replay resolves a DAILY_REPORT conflict where both sides appended (the PR #36 case) and keeps both entries' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'rebuild-records'
        $old = 'autonomous/T-011-quality-a11y-privacy'
        New-BehindTaskBranch $repo $old "# DAILY_REPORT`n`n## T-029`n- merged`n" "# DAILY_REPORT`n`n## T-011`n- tests`n" | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        $text = Get-Content -Raw (Join-Path $repo '.autonomous-dev/DAILY_REPORT.md')
        Assert-True ($text -match '## T-029' -and $text -match '## T-011' -and $text -notmatch '<<<<<<<|>>>>>>>|=======') "both entries kept: $text"
        Assert-Equal 1 ([regex]::Matches($text, '# DAILY_REPORT')).Count 'header not duplicated'
    }

    Test-Case '5o. Replay with a conflict outside autonomous records stops with STOP_REBUILD_CONFLICT and changes nothing' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'rebuild-conflict'
        $old = 'autonomous/T-011-quality-a11y-privacy'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Set-TestFile $repo 'docs/a.md' 'doc from the task'; Invoke-TestGit $repo @('commit', '--quiet', '-am', 'task edits doc') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestFile $repo 'docs/a.md' 'doc from main'; Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main edits doc') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $sha = Invoke-TestGit $repo @('rev-parse', 'HEAD')
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'STOP_REBUILD_CONFLICT' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal $old (Invoke-TestGit $repo @('branch', '--show-current')) 'still on the task branch'
        Assert-Equal $sha (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'branch not moved'
        Assert-True (-not (Invoke-TestGit $repo @('branch', '--list', "$old-2"))) 'no rebuilt branch left behind'
        Assert-Equal 1 @((Invoke-TestGit $repo @('worktree', 'list')) -split "`n").Count 'temporary worktree removed'
    }

    Test-Case '5p. Carrying a record whose working copy uses LF while HEAD/target use CRLF does not duplicate the file (2026-12-10 TASKS.md)' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'carry-eol'
        $crlf = "# TASKS`r`n`r`n### T-011`r`n- Status: TODO`r`n`r`n### T-028`r`n- Status: DONE`r`n"
        Set-TestText $repo '.autonomous-dev/TASKS.md' $crlf
        Invoke-TestGit $repo @('add', '-A') | Out-Null; Invoke-TestGit $repo @('commit', '--quiet', '-m', 'tasks crlf') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $old = 'autonomous/T-011-quality-verification'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestText $repo '.autonomous-dev/TASKS.md' ($crlf + "`r`n### T-029`r`n- Status: DONE`r`n")
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main adds T-029') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-TestText $repo '.autonomous-dev/TASKS.md' "# TASKS`n`n### T-011`n- Status: IN_PROGRESS`n`n### T-028`n- Status: DONE`n"   # a run rewrote it with LF
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        $text = Get-Content -Raw (Join-Path $repo '.autonomous-dev/TASKS.md')
        Assert-Equal 1 ([regex]::Matches($text, '# TASKS')).Count "header once: $text"
        Assert-Equal 1 ([regex]::Matches($text, '### T-028')).Count 'no duplicated sections'
        Assert-True ($text -match 'IN_PROGRESS' -and $text -match '### T-029' -and $text -notmatch 'Status: TODO') "both changes applied: $text"
    }

    Test-Case '5q. Both sides edited the same existing record line: no union duplicate, STOP_SWITCH_FAILED, nothing changed' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'carry-sameline'
        Set-TestText $repo '.autonomous-dev/TASKS.md' "# TASKS`n- Status: TODO`n"
        Invoke-TestGit $repo @('add', '-A') | Out-Null; Invoke-TestGit $repo @('commit', '--quiet', '-m', 'tasks') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $old = 'autonomous/T-011-quality-verification'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $old, 'origin/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Set-TestText $repo '.autonomous-dev/TASKS.md' "# TASKS`n- Status: DONE (main)`n"
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'main') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', $old) | Out-Null
        Invoke-TestGit $repo @('fetch', '--quiet', 'origin') | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-TestText $repo '.autonomous-dev/TASKS.md' "# TASKS`n- Status: IN_PROGRESS (run)`n"
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before | Out-Null
        $hash = Get-WorktreeFileHash $repo '.autonomous-dev/TASKS.md'
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-011' -Slug 'quality-a11y-privacy' -Config $baseConfig
        Assert-Equal 'STOP_SWITCH_FAILED' $r.Result "prepare result: $($r.Messages -join ' | ')"
        Assert-Equal $hash (Get-WorktreeFileHash $repo '.autonomous-dev/TASKS.md') 'record untouched'
        Assert-Equal $old (Invoke-TestGit $repo @('branch', '--show-current')) 'branch unchanged'
    }

    Test-Case '4c. Run outcome: DONE starts the next session, blocked/limit/WAIT_UNTIL wait, errors retry then stop; the runner parses and passes -PreviousOwned' {
        $cfg = @{ RecheckMinutes = 60; RetryDelayMinutes = 5; MaxConsecutiveErrors = 3 }
        $o = Get-RunOutcome -OutputText "work`nAUTONOMOUS_STATUS: DONE" -ExitCode 0 -ConsecutiveErrors 2 -ConsecutiveMissingMarkers 1 -Config $cfg
        Assert-Equal 'NEXT' $o.Action 'DONE -> next fresh session'
        Assert-Equal 0 $o.ConsecutiveErrors 'error streak reset'
        $o = Get-RunOutcome -OutputText "AUTONOMOUS_STATUS: STOP_BLOCKED" -ExitCode 0 -ConsecutiveErrors 0 -ConsecutiveMissingMarkers 0 -Config $cfg
        Assert-Equal 'WAIT' $o.Action 'blocked waits and rechecks (independent tasks are picked next run)'
        Assert-Equal 60 $o.Minutes 'recheck minutes'
        $o = Get-RunOutcome -OutputText "AUTONOMOUS_STATUS: STOP_NO_TASKS" -ExitCode 0 -ConsecutiveErrors 0 -ConsecutiveMissingMarkers 0 -Config $cfg
        Assert-Equal 'EXIT' $o.Action 'no tasks exits (scheduler restarts later)'
        Assert-Equal 'NO_TASKS' $o.State 'state'
        $now = [datetime]'2026-12-10T10:00:00'
        $o = Get-RunOutcome -OutputText "AUTONOMOUS_STATUS: WAIT_UNTIL=$(([DateTimeOffset]$now).AddMinutes(12).ToString('o'))" -ExitCode 0 -ConsecutiveErrors 0 -ConsecutiveMissingMarkers 0 -Config $cfg -Now $now
        Assert-Equal 'WAIT' $o.Action 'wait until'
        Assert-Equal 12 $o.Minutes 'waits until the given time'
        $o = Get-RunOutcome -OutputText "Claude usage limit reached; resets at 3pm" -ExitCode 1 -ConsecutiveErrors 0 -ConsecutiveMissingMarkers 0 -Config $cfg
        Assert-Equal 'WAIT' $o.Action 'usage limit waits (not counted as an error)'
        Assert-Equal 0 $o.ConsecutiveErrors 'limit is not an error'
        $errors = 0; $missing = 0; $actions = @()
        foreach ($i in 1..3) {
            $o = Get-RunOutcome -OutputText 'crashed' -ExitCode 1 -ConsecutiveErrors $errors -ConsecutiveMissingMarkers $missing -Config $cfg
            $errors = $o.ConsecutiveErrors; $missing = $o.ConsecutiveMissingMarkers; $actions += "$($o.Action):$($o.Minutes)"
        }
        Assert-Equal 'WAIT:5,WAIT:5,EXIT:0' ($actions -join ',') 'retries after RetryDelayMinutes, stops at MaxConsecutiveErrors'
        Assert-Equal 'ERROR_STOP' $o.State 'error stop state'
        $o = Get-RunOutcome -OutputText "AUTONOMOUS_STATUS: DONE" -ExitCode 1 -ConsecutiveErrors 0 -ConsecutiveMissingMarkers 0 -Config $cfg
        Assert-Equal 'WAIT' $o.Action 'non-zero exit with a marker is retried'
        $tokens = $null; $parseErrors = $null
        [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot '..\autonomous-dev.ps1'), [ref]$tokens, [ref]$parseErrors) | Out-Null
        Assert-Equal 0 @($parseErrors).Count "runner script parses: $($parseErrors -join '; ')"
        $runner = Get-Content -Raw (Join-Path $PSScriptRoot '..\autonomous-dev.ps1')
        Assert-True ($runner -match 'Update-WorktreeOwnership[^\r\n]*-PreviousOwned \$ownedBefore') 'runner passes the pre-run manifest'
        Assert-True ($runner -match 'Get-RunOutcome') 'runner uses Get-RunOutcome'
        Assert-True ($runner -notmatch 'switch \(\$outcome') 'no switch around loop control'
    }

    Test-Case '4b. A record re-recorded during a run (carried across a switch) stays autonomous after the run; a later user edit does not' {
        $repo = New-TestRepo 'rerecord'
        $before0 = Get-WorktreeSnapshot -ProjectRoot $repo
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'run 12 record' -Encoding utf8
        Update-WorktreeOwnership -ProjectRoot $repo -Before $before0 | Out-Null
        # run 13 starts: the runner snapshots, then prepare-task-branch merges the record and re-records its hash
        $snapshot = Get-WorktreeSnapshot -ProjectRoot $repo
        $ownedBefore = Read-WorktreeOwnership -ProjectRoot $repo
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'merged from main' -Encoding utf8
        Set-WorktreeOwnershipEntries -ProjectRoot $repo -Paths @('.autonomous-dev/BLOCKERS.md')
        $owned = Update-WorktreeOwnership -ProjectRoot $repo -Before $snapshot -PreviousOwned $ownedBefore
        Assert-True ($owned.Contains('.autonomous-dev/BLOCKERS.md')) 'still owned with -PreviousOwned'
        Assert-Equal 'AUTONOMOUS_RECORDS_ONLY' (Get-WorktreeClassification -ProjectRoot $repo).State 'next run is not blocked'
        # same flow with an old runner that does not pass -PreviousOwned
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'merged again' -Encoding utf8
        $snapshot2 = Get-WorktreeSnapshot -ProjectRoot $repo
        Set-WorktreeOwnershipEntries -ProjectRoot $repo -Paths @('.autonomous-dev/BLOCKERS.md')
        Update-WorktreeOwnership -ProjectRoot $repo -Before $snapshot2 | Out-Null
        Assert-Equal 'AUTONOMOUS_RECORDS_ONLY' (Get-WorktreeClassification -ProjectRoot $repo).State 'kept without -PreviousOwned too'
        # a user edit afterwards is still protected
        Add-Content -LiteralPath (Join-Path $repo '.autonomous-dev/BLOCKERS.md') -Value 'user note' -Encoding utf8
        Assert-Equal 'USER_CHANGES' (Get-WorktreeClassification -ProjectRoot $repo).State 'user edit still protected'
    }

    # 8. Dedicated runner worktree (T-034): the user's tree never blocks; unexpected changes are quarantined, not fatal
    Test-Case '8a. Changes in the user (control) tree (e.g. AGENTS.md written by next dev) do not block: a runner worktree is created from origin/main' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'rw-control'
        Set-TestFile $repo 'AGENTS.md' 'written by next dev'
        Add-Content -LiteralPath (Join-Path $repo 'docs/a.md') -Value 'user edit' -Encoding utf8
        $before = Invoke-TestGit $repo @('status', '--porcelain')
        $w = Get-RunnerWorktreePath -ControlRoot $repo -Config @{ RunnerWorktree = '' }
        Assert-Equal ((Split-Path $repo -Parent) + [IO.Path]::DirectorySeparatorChar + 'rw-control-autonomous') $w 'default path is the sibling <name>-autonomous'
        $r = Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w
        Assert-Equal 'CREATED' $r.Action "init: $($r.Message)"
        Assert-Equal 'CLEAN' (Get-WorktreeClassification -ProjectRoot $w).State 'runner worktree clean'
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main')) (Invoke-TestGit $w @('rev-parse', 'HEAD')) 'at origin/main'
        Assert-Equal $before (Invoke-TestGit $repo @('status', '--porcelain')) 'user tree untouched'
        Assert-Equal 'READY' (Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w).Action 'second check is READY'
        $p = Invoke-PrepareTaskBranch -ProjectRoot $w -TaskId 'T-100' -Slug 'next-task' -Config $baseConfig
        Assert-Equal 'CREATED' $p.Result "a task branch can be prepared in the runner worktree: $($p.Messages -join ' | ')"
    }

    Test-Case '8b. Unexpected changes in the runner worktree are quarantined unchanged (HEAD detached) and work continues in a fresh worktree' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'rw-quarantine'
        $w = Join-Path $tempRoot 'rw-quarantine-runner'
        Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w | Out-Null
        $p = Invoke-PrepareTaskBranch -ProjectRoot $w -TaskId 'T-101' -Slug 'work' -Config $baseConfig
        Set-TestFile $w 'src/work.txt' 'committed work'
        Invoke-TestGit $w @('add', '-A') | Out-Null; Invoke-TestGit $w @('commit', '--quiet', '-m', 'work') | Out-Null
        Set-TestFile $w 'AGENTS.md' 'not made by the runner'
        Add-Content -LiteralPath (Join-Path $w '.autonomous-dev/TASKS.md') -Value 'edited outside a run' -Encoding utf8
        $r = Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w -Now ([datetime]'2026-12-11T08:00:00')
        Assert-Equal 'QUARANTINED' $r.Action "init: $($r.Message)"
        $q = "$w-quarantine-20261211-080000"
        Assert-Equal $q $r.Quarantined 'quarantine path'
        Assert-Equal 'not made by the runner' (Get-Content -Raw (Join-Path $q 'AGENTS.md')).Trim() 'untracked file kept'
        Assert-True ((Get-Content -Raw (Join-Path $q '.autonomous-dev/TASKS.md')) -match 'edited outside a run') 'modification kept'
        Assert-True (Test-Path (Join-Path $q 'QUARANTINE.md')) 'reason recorded'
        Assert-Equal '' (Invoke-TestGit $q @('branch', '--show-current')) 'quarantined HEAD detached'
        Assert-Equal 'CLEAN' (Get-WorktreeClassification -ProjectRoot $w).State 'fresh runner worktree'
        Assert-Equal 1 @(Get-QuarantinedRunnerWorktrees -ControlRoot $repo -WorkRoot $w).Count 'quarantine listed'
        $again = Invoke-PrepareTaskBranch -ProjectRoot $w -TaskId 'T-101' -Slug 'work' -Config $baseConfig
        Assert-Equal 'RESUMED' $again.Result "the task branch is resumed in the fresh worktree: $($again.Messages -join ' | ')"
        Assert-True (Test-Path (Join-Path $w 'src/work.txt')) 'committed work available'
    }

    Test-Case '8c. Autonomous-owned uncommitted changes in the runner worktree are kept in place (not quarantined)' {
        $repo = New-TestRepo 'rw-owned'
        $w = Join-Path $tempRoot 'rw-owned-runner'
        Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w | Out-Null
        $before = Get-WorktreeSnapshot -ProjectRoot $w
        Add-Content -LiteralPath (Join-Path $w '.autonomous-dev/BLOCKERS.md') -Value 'run record' -Encoding utf8
        Update-WorktreeOwnership -ProjectRoot $w -Before $before | Out-Null
        $r = Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w
        Assert-Equal 'READY' $r.Action "init: $($r.Message)"
        Assert-True ((Get-Content -Raw (Join-Path $w '.autonomous-dev/BLOCKERS.md')) -match 'run record') 'record kept'
    }

    Test-Case '8d. A leftover non-worktree folder at the runner path is moved aside (not deleted); the runner worktree must not be the user tree' {
        $repo = New-TestRepo 'rw-stray'
        $w = Join-Path $tempRoot 'rw-stray-runner'
        Set-TestFile $w 'leftover.txt' 'keep me'
        $r = Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w -Now ([datetime]'2026-12-11T09:00:00')
        Assert-Equal 'QUARANTINED' $r.Action "init: $($r.Message)"
        Assert-Equal 'keep me' (Get-Content -Raw (Join-Path "$w-quarantine-20261211-090000" 'leftover.txt')).Trim() 'leftover kept'
        Assert-Equal 'CLEAN' (Get-WorktreeClassification -ProjectRoot $w).State 'worktree created'
        $self = Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $repo
        Assert-Equal 'FAILED' $self.Action 'control tree refused'
    }

    Test-Case '8e. A task branch checked out in the user tree is rebuilt as -2 in the runner worktree (no STOP_SWITCH_FAILED)' {
        $env:FAKE_GH_MODE = 'verified'; $env:FAKE_GH_MERGED = ''
        $repo = New-TestRepo 'rw-elsewhere'
        $b = 'autonomous/T-102-feature'
        Invoke-TestGit $repo @('switch', '--quiet', '-c', $b, 'origin/main') | Out-Null
        Set-TestFile $repo 'src/f.txt' 'f'; Invoke-TestGit $repo @('add', '-A') | Out-Null; Invoke-TestGit $repo @('commit', '--quiet', '-m', 'feature') | Out-Null
        $sha = Invoke-TestGit $repo @('rev-parse', 'HEAD')
        $w = Join-Path $tempRoot 'rw-elsewhere-runner'
        Initialize-RunnerWorktree -ControlRoot $repo -WorkRoot $w | Out-Null
        $r = Invoke-PrepareTaskBranch -ProjectRoot $w -TaskId 'T-102' -Slug 'feature' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result "prepare: $($r.Messages -join ' | ')"
        Assert-Equal "$b-2" (Invoke-TestGit $w @('branch', '--show-current')) 'rebuilt branch'
        Assert-True (Test-Path (Join-Path $w 'src/f.txt')) 'commit replayed'
        Assert-Equal $b (Invoke-TestGit $repo @('branch', '--show-current')) 'user tree branch unchanged'
        Assert-Equal $sha (Invoke-TestGit $repo @('rev-parse', 'HEAD')) 'user tree HEAD unchanged'
    }

    Test-Case '8f. The runner runs Claude only in the runner worktree, retries (never stops) when it cannot be prepared, and RunnerWorktree is a local key' {
        $runner = Get-Content -Raw (Join-Path $PSScriptRoot '..\autonomous-dev.ps1')
        Assert-True ($runner -match 'Push-Location \$workRoot') 'Claude cwd is the runner worktree'
        Assert-True ($runner -notmatch 'BLOCKED_USER_CHANGES') 'no wait-for-user-changes state any more'
        Assert-True ($runner -match 'Initialize-RunnerWorktree') 'worktree prepared each iteration'
        Assert-True ($runner -match "Wait-UntilNextCheck -Minutes \(\[int\]\`$config.RetryDelayMinutes\) -Reason 'Runner worktree preparation failed'") 'preparation failure retries'
        Assert-True ($runner -match 'Update-WorktreeOwnership -ProjectRoot \$workRoot') 'ownership tracked in the runner worktree'
        $tmpCfg = Join-Path $tempRoot 'cfg-rw'
        New-Item -ItemType Directory -Force -Path $tmpCfg | Out-Null
        Copy-Item (Join-Path $autonomousDir 'config.psd1') $tmpCfg
        Set-Content -LiteralPath (Join-Path $tmpCfg 'config.local.psd1') -Value "@{ RunnerWorktree = 'D:/elsewhere' }" -Encoding utf8
        Assert-Equal 'D:/elsewhere' ([string](Get-AutonomousConfig -AutonomousDir $tmpCfg).RunnerWorktree) 'local override accepted'
    }

    Test-Case '8g. The launcher runs the runner code of origin/main (not the user tree checkout), copies config.local, and picks up merged updates' {
        $repo = New-TestRepo 'rw-code' -WithAutonomousScripts
        Set-Content -LiteralPath (Join-Path $repo 'autonomous/config.local.psd1') -Value "@{ StartAt = '07:00' }" -Encoding utf8
        $c1 = Install-RunnerCode -ControlRoot $repo -BaseBranch 'main'
        Assert-True $c1.Ok "install: $($c1.Message)"
        Assert-Equal (Invoke-TestGit $repo @('rev-parse', 'origin/main:autonomous')) $c1.Tree 'tree of origin/main'
        Assert-True (Test-Path $c1.ScriptPath) 'runner script extracted'
        Assert-True ($c1.ScriptPath -like (Join-Path $repo '.autonomous-dev/logs/runner-bin/*')) 'in the Git-ignored runtime folder'
        Assert-True (Test-Path (Join-Path (Split-Path $c1.ScriptPath) 'lib/AutonomousCommon.ps1')) 'lib extracted'
        Assert-Equal '07:00' ([string](Get-AutonomousConfig -AutonomousDir (Split-Path $c1.ScriptPath)).StartAt) 'local config applied to the extracted copy'
        Assert-Equal '' (Invoke-TestGit $repo @('status', '--porcelain')) 'user tree unchanged (runtime folder ignored)'
        # the user's tree is on an old branch; a fix is merged on origin/main
        Invoke-TestGit $repo @('switch', '--quiet', '--detach', 'origin/main') | Out-Null
        Add-Content -LiteralPath (Join-Path $repo 'autonomous/status.ps1') -Value '# merged fix' -Encoding utf8
        Invoke-TestGit $repo @('commit', '--quiet', '-am', 'runner fix') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'HEAD:refs/heads/main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', 'autonomous/bootstrap-ci') | Out-Null
        $c2 = Install-RunnerCode -ControlRoot $repo -BaseBranch 'main'
        Assert-True ($c2.Tree -ne $c1.Tree) 'new code tree detected'
        Assert-True ((Get-Content -Raw (Join-Path (Split-Path $c2.ScriptPath) 'status.ps1')) -match 'merged fix') 'merged code is what runs'
        $runner = Get-Content -Raw (Join-Path $PSScriptRoot '..\autonomous-dev.ps1')
        Assert-True ($runner -match 'Install-RunnerCode' -and $runner -match '-Delegated -CodeTree' -and $runner -match 'exit 75') 'launcher delegates and relaunches on update'
    }

    Test-Case '8h. End to end: the scheduled runner (launcher -> origin/main code) runs Claude in the runner worktree despite user changes, and DONE starts the next session' {
        $repo = New-TestRepo 'rw-e2e' -WithAutonomousScripts
        Set-Content -LiteralPath (Join-Path $repo 'autonomous/config.local.psd1') -Value "@{ StartAt = '00:00'; EndAt = '23:59'; MaxRunsPerDay = 2 }" -Encoding utf8
        Set-TestFile $repo 'AGENTS.md' 'written by next dev in the user tree'
        $bin = Join-Path $tempRoot 'rw-e2e-bin'
        New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item $fakeGh (Join-Path $bin 'gh.ps1')
        $claudeLog = Join-Path $tempRoot 'rw-e2e-claude.log'
        Set-Content -LiteralPath (Join-Path $bin 'claude.ps1') -Encoding utf8 -Value @"
`$a = `$args -join ' '
if (`$a -eq '--version') { '2.1.300 (Claude Code)'; exit 0 }
if (`$a -like 'auth status*') { '{"authMethod":"claude.ai"}'; exit 0 }
Add-Content -LiteralPath '$claudeLog' -Value (Get-Location).Path -Encoding utf8
'did one task'
'AUTONOMOUS_STATUS: DONE'
exit 0
"@
        $oldPath = $env:PATH; $oldKey = $env:ANTHROPIC_API_KEY
        try {
            $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
            $env:ANTHROPIC_API_KEY = ''
            $out = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $repo 'autonomous/autonomous-dev.ps1') 2>&1
            $code = $LASTEXITCODE
        } finally { $env:PATH = $oldPath; $env:ANTHROPIC_API_KEY = $oldKey }
        $events = Get-Content -Raw (Join-Path $repo '.autonomous-dev/RUNNER_EVENTS.md') -ErrorAction SilentlyContinue
        $state = Get-Content -Raw (Join-Path $repo '.autonomous-dev/RUN_STATE.md') -ErrorAction SilentlyContinue
        Assert-Equal 0 $code "runner exit code; output: $($out -join ' | ') events: $events"
        $w = Get-RunnerWorktreePath -ControlRoot $repo -Config @{ RunnerWorktree = '' }
        $runs = @(Get-Content -LiteralPath $claudeLog -ErrorAction SilentlyContinue)
        Assert-Equal 2 $runs.Count "two Claude sessions (DONE -> next session). state: $state events: $events"
        foreach ($r in $runs) { Assert-Equal ([IO.Path]::GetFullPath($w)) ([IO.Path]::GetFullPath($r)) 'Claude ran in the runner worktree' }
        Assert-True ($state -match 'DAILY_RUN_LIMIT') "stopped only by the configured daily limit: $state"
        Assert-True ($events -notmatch 'User changes present') 'user tree change did not block'
        Assert-True (@(Get-ChildItem (Join-Path $repo '.autonomous-dev/logs/runner-bin') -Directory).Count -ge 1) 'ran the extracted origin/main code'
        Assert-Equal '?? AGENTS.md' (Invoke-TestGit $repo @('status', '--porcelain')) 'user tree untouched'
    }

    # 6. Protection unverifiable -> safe stop
    Test-Case '6. Protection API permission error is UNVERIFIABLE and the merge gate refuses' {
        $env:FAKE_GH_MODE = 'forbidden'
        $status = Get-MainProtectionStatus -BaseBranch 'main' -RequiredCheck 'quality'
        Assert-Equal 'UNVERIFIABLE' $status.Result 'status'
        $threw = $false
        try { Assert-MainProtectionForMerge -BaseBranch 'main' -RequiredCheck 'quality' | Out-Null } catch { $threw = $_.Exception.Message -match 'Merge denied' }
        Assert-True $threw 'merge gate must throw'
    }

    Test-Case '6b. merge-approved-pr.ps1 stops before any merge when protection is unverifiable' {
        $env:FAKE_GH_MODE = 'forbidden'
        $repo = New-TestRepo 'mergegate' -WithAutonomousScripts
        if (Test-Path $env:FAKE_GH_LOG) { Remove-Item $env:FAKE_GH_LOG }
        $run = Invoke-ScriptWithFakeGh (Join-Path $repo 'autonomous/merge-approved-pr.ps1') '-PullRequestNumber 1 -WaitForChecksMinutes 0'
        Assert-True ($run.ExitCode -ne 0) 'script must fail'
        Assert-True ($run.Output -match 'UNVERIFIABLE') "output should explain UNVERIFIABLE: $($run.Output)"
        Assert-True ((@(Get-GhCalls) -match 'branches/main/protection').Count -gt 0) 'fake gh must have been consulted'
        Assert-True (-not ((Get-GhCalls) -match '^pr (merge|view)')) 'no PR read/merge attempted after the protection failure'
    }

    Test-Case '6c. check-main-protection.ps1 exits 3 on permission errors and 0 only when verified' {
        $repo = New-TestRepo 'checkscript' -WithAutonomousScripts
        $env:FAKE_GH_MODE = 'forbidden'
        $run = Invoke-ScriptWithFakeGh (Join-Path $repo 'autonomous/check-main-protection.ps1')
        Assert-Equal 3 $run.ExitCode "exit code (output: $($run.Output))"
        Assert-True ($run.Output -match 'MAIN_PROTECTION=UNVERIFIABLE') 'output'
        $env:FAKE_GH_MODE = 'verified'
        $run = Invoke-ScriptWithFakeGh (Join-Path $repo 'autonomous/check-main-protection.ps1')
        Assert-Equal 0 $run.ExitCode "exit code (output: $($run.Output))"
    }

    Test-Case '6d. Protection evaluation: not configured / incomplete / ruleset-only / rules API error' {
        $env:FAKE_GH_MODE = 'notprotected'
        Assert-Equal 'NOT_CONFIGURED' (Get-MainProtectionStatus -BaseBranch 'main' -RequiredCheck 'quality').Result 'not protected'
        $env:FAKE_GH_MODE = 'incomplete'
        $s = Get-MainProtectionStatus -BaseBranch 'main' -RequiredCheck 'quality'
        Assert-Equal 'INCOMPLETE' $s.Result 'missing quality / force push allowed'
        Assert-True (($s.Missing -contains 'required_status_check:quality') -and ($s.Missing -contains 'force_push_blocked')) "missing: $($s.Missing -join ',')"
        $env:FAKE_GH_MODE = 'rulesets'
        Assert-Equal 'VERIFIED' (Get-MainProtectionStatus -BaseBranch 'main' -RequiredCheck 'quality').Result 'ruleset-only protection'
        $env:FAKE_GH_MODE = 'ruleserror'
        Assert-Equal 'UNVERIFIABLE' (Get-MainProtectionStatus -BaseBranch 'main' -RequiredCheck 'quality').Result 'classic ok but rules unreadable must not pass'
    }

    Test-Case '6e. T-000 branch creation proceeds when protection is unverifiable, but reports it' {
        $env:FAKE_GH_MODE = 'forbidden'
        $repo = New-TestRepo 'prepareforbidden'
        $r = Invoke-PrepareTaskBranch -ProjectRoot $repo -TaskId 'T-000' -Slug 'git-baseline' -Config $baseConfig
        Assert-Equal 'CREATED' $r.Result 'branch creation is allowed'
        Assert-Equal 'UNVERIFIABLE' $r.MainProtection 'protection must be reported as unverifiable'
        Assert-True (($r.Messages -join ' ') -match 'refuse to merge') 'merge refusal is explained'
    }

    Test-Case '7. Publish guard: untracking a runtime file is allowed; adding or modifying one is blocked' {
        $repo = New-TestRepo 'publishguard'
        Invoke-TestGit $repo @('switch', '--quiet', 'main') | Out-Null
        Set-TestFile $repo '.autonomous-dev/RUN_STATE.md' 'legacy'
        Invoke-TestGit $repo @('add', '-f', '.autonomous-dev/RUN_STATE.md') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'legacy tracked runtime') | Out-Null
        Invoke-TestGit $repo @('push', '--quiet', 'origin', 'main') | Out-Null
        Invoke-TestGit $repo @('switch', '--quiet', '-c', 'autonomous/T-000A-fix') | Out-Null
        Invoke-TestGit $repo @('rm', '--quiet', '--cached', '.autonomous-dev/RUN_STATE.md') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'untrack runtime') | Out-Null
        Assert-Equal 0 @(Get-PublishBlockedRuntimeFiles -ProjectRoot $repo -BaseRef 'origin/main').Count 'deletion must be allowed'
        Set-TestFile $repo '.autonomous-dev/RUN_COUNTER.json' '{}'
        Invoke-TestGit $repo @('add', '-f', '.autonomous-dev/RUN_COUNTER.json') | Out-Null
        Invoke-TestGit $repo @('commit', '--quiet', '-m', 'bad: add runtime') | Out-Null
        $blocked = @(Get-PublishBlockedRuntimeFiles -ProjectRoot $repo -BaseRef 'origin/main')
        Assert-True ($blocked -contains '.autonomous-dev/RUN_COUNTER.json') "adding a runtime file must be blocked: $($blocked -join ',')"
    }

    Test-Case '8. Merged-PR confirmation accepts gh state MERGED and rejects closed-unmerged / open PRs' {
        Assert-True (Test-PullRequestMerged ([pscustomobject]@{ state = 'MERGED'; mergedAt = '2026-12-07T17:09:42Z' })) 'MERGED (actual gh output for PR #1)'
        Assert-True (Test-PullRequestMerged ([pscustomobject]@{ state = 'CLOSED'; mergedAt = '2026-12-07T17:09:42Z' })) 'CLOSED with mergedAt'
        Assert-True (-not (Test-PullRequestMerged ([pscustomobject]@{ state = 'CLOSED'; mergedAt = '' }))) 'closed without merge'
        Assert-True (-not (Test-PullRequestMerged ([pscustomobject]@{ state = 'OPEN'; mergedAt = $null }))) 'open'
        Assert-True (-not (Test-PullRequestMerged $null)) 'null'
        $script = Get-Content -Raw (Join-Path $autonomousDir 'merge-approved-pr.ps1')
        Assert-True ($script -match 'Test-PullRequestMerged \$after') 'merge-approved-pr.ps1 must use Test-PullRequestMerged'
    }

    Test-Case 'P. Every autonomous PowerShell script parses without errors' {
        $bad = @()
        foreach ($file in Get-ChildItem -LiteralPath $autonomousDir -Recurse -Filter '*.ps1') {
            $errors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
            if ($errors) { $bad += "$($file.Name): $($errors[0].Message)" }
        }
        Assert-Equal 0 $bad.Count ($bad -join '; ')
    }

    # Repository invariant (also enforced by scripts/validate_project.py in CI)
    Test-Case 'R. This repository tracks no runtime files' {
        $tracked = @(& git -C $repoRoot ls-files -- (Get-AutonomousRuntimePaths) 2>$null | Where-Object { $_ })
        Assert-Equal 0 $tracked.Count "tracked runtime files: $($tracked -join ', ')"
    }
} finally {
    Remove-Item Function:\gh -ErrorAction SilentlyContinue
    Remove-Item Env:FAKE_GH_MODE -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force -LiteralPath $tempRoot -ErrorAction SilentlyContinue
}

$failed = @($results | Where-Object { -not $_.Passed })
Write-Host ''
Write-Host "Autonomous runner tests: $($results.Count - $failed.Count) passed, $($failed.Count) failed, $($results.Count) total"
if ($failed.Count -gt 0) { exit 1 }
exit 0
