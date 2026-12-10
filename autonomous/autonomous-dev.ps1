[CmdletBinding()]
param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ProjectRoot = (Resolve-Path $ProjectRoot).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$statePaths = Get-AutonomousStatePaths $ProjectRoot
$stateDir = $statePaths.StateDir
$logsDir = $statePaths.LogsDir
$stopPath = $statePaths.Stop
$lockPath = $statePaths.Lock
$runCounterPath = $statePaths.RunCounter
New-Item -ItemType Directory -Force -Path $stateDir, $logsDir | Out-Null

# The runner writes ONLY Git-ignored runtime files (RUN_STATE.md, RUN_COUNTER.json,
# RUNNING.lock, RUNNER_EVENTS.md, WORKTREE_OWNERSHIP.json, logs/). It never edits the
# tracked development records, so it can never make the worktree dirty by itself (ADR-011).
$config = $null
function Write-RunnerState([string]$State, [string]$Details = '') {
    Write-RunState -ProjectRoot $ProjectRoot -State $State -Details $Details -Config $config
}
function Add-Blocker([string]$Id, [string]$Description, [string]$Evidence) {
    Add-RunnerEvent -ProjectRoot $ProjectRoot -Message "BLOCKER ${Id}: $Description / $Evidence / 利用者の手動対応が必要（認証情報や秘密値は記録しない）"
}
function Add-RunnerReport([string]$Message) {
    Add-RunnerEvent -ProjectRoot $ProjectRoot -Message $Message
}

try {
    $config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
} catch {
    Add-Blocker -Id 'RUNNER-CONFIG' -Description 'autonomous/config.psd1 または config.local.psd1 が不正' -Evidence $_.Exception.Message
    Write-RunnerState -State 'BLOCKED' -Details 'Invalid config; see RUNNER_EVENTS.md.'
    exit 2
}

function Get-CurrentTimeSpan {
    $now = Get-Date
    return $now.TimeOfDay
}

function Wait-UntilNextCheck([int]$Minutes, [string]$Reason) {
    $seconds = [Math]::Max(30, $Minutes * 60)
    $end = (Get-Date).AddSeconds($seconds)
    Write-RunnerState -State 'WAITING' -Details "$Reason; next check $($end.ToString('yyyy-MM-dd HH:mm:ss zzz'))"
    while ((Get-Date) -lt $end) {
        if (Test-Path $stopPath) {
            Write-RunnerState -State 'STOPPED' -Details 'STOP file detected while waiting; runner exited.'
            Add-RunnerReport 'STOP file detected while waiting; runner exited.'
            return $false
        }
        $now = Get-Date
        $endTime = [TimeSpan]::Parse($config.EndAt)
        if ($now.TimeOfDay -ge $endTime) {
            Write-RunnerState -State 'WINDOW_CLOSED' -Details 'Configured daily end time reached while waiting.'
            return $false
        }
        Start-Sleep -Seconds 15
    }
    return $true
}

# Prevent duplicate runners with an OS-level exclusive file handle.
$lockStream = $null
try {
    try {
        $lockStream = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    } catch {
        Write-RunnerState -State 'ALREADY_RUNNING' -Details 'Another process holds RUNNING.lock.'
        exit 0
    }
    $lockStream.SetLength(0)
    $lockBytes = [System.Text.Encoding]::UTF8.GetBytes("PID=$PID`nStarted=$(Get-Date -Format o)`n")
    $lockStream.Write($lockBytes, 0, $lockBytes.Length)
    $lockStream.Flush()

    if (Test-Path $stopPath) {
        Write-RunnerState -State 'STOPPED' -Details 'STOP file exists; remove it with start.ps1 to resume.'
        exit 0
    }

    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
        Add-Blocker -Id 'RUNNER-CLI' -Description 'Claude Code CLIがPATHに見つからない' -Evidence 'Get-Command claude failed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Claude Code CLI not found.'
        exit 2
    }

    # Unattended execution requires Claude Code v2.1.268+ for the documented
    # permission-prompt behavior and JSON authMethod verification.
    $versionText = (& claude --version 2>&1 | Out-String).Trim()
    $versionMatch = [regex]::Match($versionText, '(?<version>\d+\.\d+\.\d+)')
    if (-not $versionMatch.Success -or [version]$versionMatch.Groups['version'].Value -lt [version]'2.1.268') {
        Add-Blocker -Id 'RUNNER-CLI-VERSION' -Description 'Claude Code CLIが自律ランナーの最低バージョンを満たさない' -Evidence 'Required: Claude Code v2.1.268+. Run claude update and rerun setup-check.'
        Write-RunnerState -State 'BLOCKED' -Details 'Update Claude Code CLI to v2.1.268 or later.'
        exit 2
    }

    # Pro users should authenticate with Claude OAuth. Do not display or log the key value.
    if (-not [string]::IsNullOrWhiteSpace($env:ANTHROPIC_API_KEY)) {
        Add-Blocker -Id 'RUNNER-API-KEY' -Description 'ANTHROPIC_API_KEY環境変数が設定されているためPro OAuth利用か確認が必要' -Evidence 'Environment variable is present; value intentionally not read or logged.'
        Write-RunnerState -State 'BLOCKED' -Details 'ANTHROPIC_API_KEY is present. Remove it if Pro OAuth is intended; never log the value.'
        exit 2
    }

    $authText = (& claude auth status 2>&1 | Out-String)
    $authExit = $LASTEXITCODE
    if ($authExit -ne 0) {
        Add-Blocker -Id 'RUNNER-AUTH' -Description 'Claude Code認証が必要' -Evidence 'claude auth status returned non-zero; output suppressed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Run claude auth login manually in a terminal.'
        exit 2
    }
    try {
        $authStatus = $authText | ConvertFrom-Json
        if ([string]$authStatus.authMethod -notin @('claude.ai','oauth_token')) {
            Add-Blocker -Id 'RUNNER-AUTH-METHOD' -Description 'Claude.aiサブスクリプションOAuth以外の認証方式' -Evidence 'authMethod is not claude.ai/oauth_token; response details suppressed.'
            Write-RunnerState -State 'BLOCKED' -Details 'Use Claude subscription OAuth, not API-key or third-party billing.'
            exit 2
        }
    } catch {
        Add-Blocker -Id 'RUNNER-AUTH-JSON' -Description 'Claude Codeの認証方式を確認できない' -Evidence 'claude auth status JSON could not be parsed; response suppressed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Could not verify Claude subscription OAuth.'
        exit 2
    }

    # GitHub automation is enabled only through the guarded PR scripts.
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Add-Blocker -Id 'RUNNER-GH-CLI' -Description 'GitHub CLI (gh)がPATHに見つからない' -Evidence 'Get-Command gh failed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Install GitHub CLI before push/PR/merge automation.'
        exit 2
    }
    & gh auth status --hostname github.com *> $null
    if ($LASTEXITCODE -ne 0) {
        Add-Blocker -Id 'RUNNER-GH-AUTH' -Description 'GitHub CLI認証が利用できない' -Evidence 'gh auth status returned non-zero; credentials suppressed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Run gh auth login manually.'
        exit 2
    }
    $ghRepo = & gh repo view --json defaultBranchRef 2>$null | Out-String
    if ($LASTEXITCODE -ne 0) {
        Add-Blocker -Id 'RUNNER-GH-REPO' -Description 'GitHubリポジトリを解決できない' -Evidence 'gh repo view failed; remote URL suppressed.'
        Write-RunnerState -State 'BLOCKED' -Details 'Check origin and GitHub repository access.'
        exit 2
    }
    try {
        $ghRepoInfo = $ghRepo | ConvertFrom-Json
        if ([string]$ghRepoInfo.defaultBranchRef.name -ne [string]$config.GitHubBaseBranch) {
            throw 'Unexpected default branch.'
        }
    } catch {
        Add-Blocker -Id 'RUNNER-GH-BASE' -Description 'GitHub既定ブランチがmainではない、または情報を解析できない' -Evidence 'Repository metadata was invalid; raw metadata suppressed.'
        Write-RunnerState -State 'BLOCKED' -Details 'The autonomous workflow requires main as the GitHub default branch.'
        exit 2
    }

    # Clean old local logs.
    Get-ChildItem -Path $logsDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-[int]$config.LogRetentionDays) } |
        Remove-Item -Force -ErrorAction SilentlyContinue

    $maxRuns = [int]$config.MaxRunsPerDay
    $maxTurns = [int]$config.MaxTurnsPerRun
    $model = [string]$config.Model
    $consecutiveErrors = 0
    $consecutiveMissingMarkers = 0
    $today = (Get-Date).Date
    $counter = $null
    if (Test-Path $runCounterPath) {
        try { $counter = Get-Content -Raw -Path $runCounterPath | ConvertFrom-Json } catch { $counter = $null }
    }
    if ($null -eq $counter -or [string]$counter.date -ne $today.ToString('yyyy-MM-dd')) {
        $runsToday = 0
        Set-RunCounter -ProjectRoot $ProjectRoot -Date $today -Count 0
    } else {
        $runsToday = [int]$counter.count
    }
    $startAt = [TimeSpan]::Parse([string]$config.StartAt)
    $endAt = [TimeSpan]::Parse([string]$config.EndAt)

    while ($true) {
        if (Test-Path $stopPath) {
            Write-RunnerState -State 'STOPPED' -Details 'STOP file detected between tasks.'
            Add-RunnerReport 'STOP file detected; no new task started.'
            break
        }

        $now = Get-Date
        if ($now.Date -ne $today) {
            $today = $now.Date
            $runsToday = 0
            Set-RunCounter -ProjectRoot $ProjectRoot -Date $today -Count 0
            $consecutiveErrors = 0
            $consecutiveMissingMarkers = 0
        }

        if ($now.TimeOfDay -lt $startAt) {
            $wait = [Math]::Min(60, [Math]::Max(1, [int][Math]::Ceiling(($startAt - $now.TimeOfDay).TotalMinutes)))
            if (-not (Wait-UntilNextCheck -Minutes $wait -Reason 'Waiting for configured start time')) { break }
            continue
        }
        if ($now.TimeOfDay -ge $endAt) {
            Write-RunnerState -State 'WINDOW_CLOSED' -Details 'Configured daily end time reached.'
            Add-RunnerReport 'Configured end time reached; runner exited.'
            break
        }
        if ($runsToday -ge $maxRuns) {
            Write-RunnerState -State 'DAILY_RUN_LIMIT' -Details "MaxRunsPerDay=$maxRuns reached."
            Add-RunnerReport "MaxRunsPerDay=$maxRuns reached; next scheduled run will recheck."
            break
        }

        # Preflight: runtime files never block; user changes do (and no run is consumed).
        try {
            $worktree = Get-WorktreeClassification -ProjectRoot $ProjectRoot
        } catch {
            Add-Blocker -Id 'RUNNER-GIT' -Description 'git statusでworktreeを分類できない' -Evidence $_.Exception.Message
            Write-RunnerState -State 'BLOCKED' -Details 'git status failed; see RUNNER_EVENTS.md.'
            break
        }
        if ($worktree.State -eq 'USER_CHANGES') {
            Add-RunnerReport "User changes present; no Claude run started and nothing was staged/committed/stashed/discarded: $($worktree.UserChanges -join ', ')"
            if (-not (Wait-UntilNextCheck -Minutes ([int]$config.RecheckMinutes) -Reason "BLOCKED_USER_CHANGES ($($worktree.UserChanges.Count) file(s); commit or revert them yourself)")) { break }
            continue
        }

        $runsToday++
        Set-RunCounter -ProjectRoot $ProjectRoot -Date $today -Count $runsToday
        $runStamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $stdoutPath = Join-Path $logsDir "run_${runStamp}.txt"
        $prompt = @"
You are the autonomous development owner for this RIASEC diagnosis project.

Read CLAUDE.md, docs/README.md, docs/16_autonomous_development.md, docs/WORKFLOW.md, and the state files under .autonomous-dev/ before acting.

Work autonomously within the user's already-approved scope. Do not ask for approval for ordinary design, implementation, testing, review, documentation, local branch, or local commit decisions. Pick exactly one highest-priority executable task from .autonomous-dev/TASKS.md, respecting explicit order and dependencies. If a task is blocked by legal review, external credentials, Azure resource creation, user-owned assets, or another human action, record the blocker and move to an independent task. Do not stop all development merely because a publish gate remains blocked.

For the selected task:
1. Define its scope and acceptance criteria in the work record.
2. Run `pwsh -NoProfile -File autonomous/worktree-status.ps1`. Runtime files (RUN_STATE.md, RUN_COUNTER.json, RUNNING.lock, STOP, RUNNER_EVENTS.md, WORKTREE_OWNERSHIP.json, logs/, autonomous/config.local.psd1) are Git-ignored and never block. If it reports WORKTREE=USER_CHANGES, do not stage, commit, stash, revert or overwrite those files: record the blocker and end with STOP_BLOCKED. AUTONOMOUS_RECORD lines are uncommitted records from an earlier autonomous run and may be carried into the task branch and committed with the task. AUTONOMOUS_CHANGE lines are code/doc/asset changes an earlier autonomous run left uncommitted (unchanged since, verified by hash): never discard them; select the IN_PROGRESS task they belong to (see PROGRESS.md/DAILY_REPORT.md), let prepare-task-branch carry them into that task branch (CARRIED_CHANGE lines), review and test them, then commit them with that task. Always run prepare-task-branch BEFORE editing any file; editing files other than .autonomous-dev records on main is refused by a PreToolUse hook. Then run `pwsh -NoProfile -File autonomous/prepare-task-branch.ps1 -TaskId <TASK-ID> -Slug <slug>`; it resumes an existing `autonomous/<TASK-ID>-*` branch or creates one from the latest origin/main, from any current branch (including autonomous/bootstrap-ci). Being on another branch is not a blocker. Do not create, delete or reset branches yourself. Use `pwsh -NoProfile -File autonomous/check-main-protection.ps1` to check main protection; never call `gh api` directly.
3. Make only the necessary changes.
4. Run relevant tests, lint, typecheck, build, and diff checks where applicable.
5. Review the diff for requirement consistency, privacy, security, accessibility, and unintended files.
6. Update relevant docs, .autonomous-dev/PROGRESS.md, TASKS.md, DAILY_REPORT.md, BLOCKERS.md, and DECISIONS.md. Never stage or commit runtime files; stage files by explicit path, not `git add -A`.
7. If checks pass, create a local commit on a branch named `autonomous/<TASK-ID>-<slug>`. Do not commit directly on main.
8. Publish only through `pwsh -NoProfile -File autonomous/publish-pr.ps1 -Title "<title>" -Body "<PR body>"`. This guarded script pushes only the current `autonomous/*` branch and opens/updates a PR to main. Never call `git push`, `gh pr create`, or a direct remote API yourself.
9. Merge only through `pwsh -NoProfile -File autonomous/merge-approved-pr.ps1 -PullRequestNumber <number>`. It requires the configured `quality` status check to pass, a clean worktree, a mergeable non-draft PR targeting main, and the exact checked head commit. It performs a squash merge without admin bypass and fast-forwards the local main. Do not call `gh pr merge` directly.
10. Mark the task DONE only after the merge is confirmed. If checks are pending, keep the task open and wait/recheck. If checks fail, fix the same PR branch and republish through the wrapper. If branch protection or review rules reject the merge, do not bypass them; record a blocker.
11. If blocked, record exact reason and evidence, then select another independent task if available only when doing so cannot create conflicting unmerged PRs.

GitHub authority: the user has explicitly authorized feature-branch push to GitHub and merge into main through pull requests. Direct push to main, force push, branch deletion, direct merge commands, PR merge with --admin, and bypassing branch protection remain prohibited. Use only the guarded scripts in autonomous/; the PR must target main and pass the required `quality` check. Never merge if checks are missing, pending, failed, skipped, or the PR head changed after checks.

Safety: never use --dangerously-skip-permissions or bypassPermissions. Never read, print, save, or transmit .env files, API keys, OAuth tokens, passwords, private keys, or connection secrets. Do not send diagnosis answers, scores, or 2-letter diagnosis codes to Application Insights. Never deploy, create Azure resources, alter billing, or publish assets/questions whose rights gate remains unresolved.

If one task is completed, end with exactly: AUTONOMOUS_STATUS: DONE
If a timed dependency or usage window requires waiting, record it and end with: AUTONOMOUS_STATUS: WAIT_UNTIL=<ISO-8601 timestamp with offset>
If there is no executable task because all remaining tasks require a human/external action, end with: AUTONOMOUS_STATUS: STOP_BLOCKED
If TASKS.md has no TODO/IN_PROGRESS task left, end with: AUTONOMOUS_STATUS: STOP_NO_TASKS
Do not output more than one status marker. Put it on the final line.
"@

        Write-RunnerState -State 'RUNNING' -Details "run=$runsToday/$maxRuns; log=$stdoutPath"
        $output = @()
        $exitCode = 1
        $snapshotBefore = Get-WorktreeSnapshot -ProjectRoot $ProjectRoot
        $ownedBefore = Read-WorktreeOwnership -ProjectRoot $ProjectRoot
        $previousEncoding = [Console]::OutputEncoding
        try {
            # Claude CLI writes UTF-8; decode it as UTF-8 so Japanese logs are not garbled (T-014).
            [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
            $output = & claude -p --no-session-persistence --permission-mode auto --permission-prompts none --max-turns $maxTurns --model $model --output-format text $prompt 2>&1
            $exitCode = $LASTEXITCODE
        } catch {
            $output = @($_.Exception.Message)
            $exitCode = 1
        } finally {
            [Console]::OutputEncoding = $previousEncoding
        }
        $outputText = ($output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine
        Set-Content -Path $stdoutPath -Value $outputText -Encoding utf8
        try {
            $owned = Update-WorktreeOwnership -ProjectRoot $ProjectRoot -Before $snapshotBefore -PreviousOwned $ownedBefore
            if ($owned.Count -gt 0) { Add-RunnerReport "run=$runsToday left uncommitted autonomous changes (tracked by hash; carried into the task branch by the next run): $(@($owned.Keys) -join ', ')" }
        } catch {
            Add-RunnerReport "run=$runsToday could not update WORKTREE_OWNERSHIP.json; uncommitted changes will be treated as user changes. $($_.Exception.Message)"
        }

        if (Test-Path $stopPath) {
            Write-RunnerState -State 'STOPPED' -Details 'STOP file detected after the current bounded Claude task.'
            Add-RunnerReport "run=$runsToday ended after STOP was requested."
            break
        }

        $marker = [regex]::Match($outputText, '(?m)^AUTONOMOUS_STATUS:\s*(DONE|STOP_BLOCKED|STOP_NO_TASKS|WAIT_UNTIL=([^\r\n]+))\s*$')
        $limitDetected = $outputText -match '(?i)(usage limit|rate limit|limit reached|5-hour limit|weekly limit|resets at|quota exceeded)'

        if ($marker.Success -and $exitCode -eq 0) {
            $status = $marker.Groups[1].Value.Trim()
            $consecutiveErrors = 0
            $consecutiveMissingMarkers = 0

            if ($status -eq 'DONE') {
                Write-RunnerState -State 'TASK_DONE' -Details "run=$runsToday; next fresh task session follows."
                Start-Sleep -Seconds 3
                continue
            }
            elseif ($status -eq 'STOP_NO_TASKS') {
                Write-RunnerState -State 'NO_TASKS' -Details 'No executable task in TASKS.md; scheduler will recheck later.'
                Add-RunnerReport 'No executable task; this runner exited.'
                break
            }
            elseif ($status -eq 'STOP_BLOCKED') {
                if (-not (Wait-UntilNextCheck -Minutes ([int]$config.RecheckMinutes) -Reason 'All remaining tasks currently blocked')) { break }
                continue
            }
            elseif ($status -like 'WAIT_UNTIL=*') {
                $whenText = $marker.Groups[2].Value.Trim()
                $when = [DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse($whenText, [ref]$when)) {
                    $minutes = [Math]::Max(1, [int][Math]::Ceiling(($when.LocalDateTime - (Get-Date)).TotalMinutes))
                    $minutes = [Math]::Min([int]$config.RecheckMinutes, $minutes)
                } else {
                    $minutes = [int]$config.RecheckMinutes
                }
                if (-not (Wait-UntilNextCheck -Minutes $minutes -Reason "WAIT_UNTIL=$whenText")) { break }
                continue
            }
        }

        if ($limitDetected) {
            Add-RunnerReport 'Claude usage/rate limit detected. Waiting before re-check; no limit circumvention attempted.'
            if (-not (Wait-UntilNextCheck -Minutes ([int]$config.RecheckMinutes) -Reason 'Claude usage/rate limit')) { break }
            continue
        }

        if ($exitCode -ne 0 -or -not $marker.Success) {
            $consecutiveErrors++
            if (-not $marker.Success) { $consecutiveMissingMarkers++ }
            Add-RunnerReport "run=$runsToday failed or lacked a valid status marker; exitCode=$exitCode; consecutiveErrors=$consecutiveErrors. See $stdoutPath"
            if ($consecutiveErrors -ge [int]$config.MaxConsecutiveErrors -or $consecutiveMissingMarkers -ge [int]$config.MaxConsecutiveErrors) {
                Write-RunnerState -State 'ERROR_STOP' -Details 'Consecutive CLI errors or missing status markers reached configured limit.'
                break
            }
            if (-not (Wait-UntilNextCheck -Minutes ([int]$config.RetryDelayMinutes) -Reason 'Retrying after CLI error or missing status marker')) { break }
            continue
        }
    }
} finally {
    if ($null -ne $lockStream) { $lockStream.Dispose() }
    if (Test-Path $lockPath) { Remove-Item -Path $lockPath -Force -ErrorAction SilentlyContinue }
}
