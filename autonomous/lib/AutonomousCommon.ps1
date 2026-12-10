# Shared helpers for the M&U autonomous runner and its guard scripts.
# Dot-source this file: . (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
#
# Responsibilities (docs/16_autonomous_development.md §15, ADR-011):
#   - Shared config (Git) + local config overrides (Git-ignored, allowlisted keys only)
#   - Runtime state files written by the runner (Git-ignored, never part of the clean check)
#   - Worktree classification: RUNTIME / AUTONOMOUS_RECORDS / USER_CHANGES
#   - Read-only, fail-closed verification of the GitHub main branch protection
#   - Guarded transition to an `autonomous/<TASK-ID>-<slug>` branch

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

# Keys that a PC-local config may override. GitHub safety settings
# (GitHubBaseBranch, GitHubBranchPrefix, GitHubRequiredCheck, ...) are deliberately
# excluded so that a local file can never weaken the push/merge guards.
$script:LocalOverridableKeys = @(
    'StartAt', 'EndAt', 'ScheduleIntervalMinutes', 'MaxTurnsPerRun', 'MaxRunsPerDay', 'Model',
    'RetryDelayMinutes', 'MaxConsecutiveErrors', 'RecheckMinutes', 'LogRetentionDays', 'RunnerWorktree'
)

function Get-AutonomousLocalOverridableKeys { return $script:LocalOverridableKeys }

function Get-AutonomousConfig {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$AutonomousDir)

    $basePath = Join-Path $AutonomousDir 'config.psd1'
    $localPath = Join-Path $AutonomousDir 'config.local.psd1'
    $base = Import-PowerShellDataFile -LiteralPath $basePath
    $config = @{}
    foreach ($key in $base.Keys) { $config[$key] = $base[$key] }

    $applied = [System.Collections.Generic.List[string]]::new()
    if (Test-Path -LiteralPath $localPath) {
        $local = Import-PowerShellDataFile -LiteralPath $localPath
        foreach ($key in $local.Keys) {
            if ($key -notin $script:LocalOverridableKeys) {
                throw "autonomous/config.local.psd1: key '$key' cannot be overridden locally. Allowed keys: $($script:LocalOverridableKeys -join ', ')"
            }
            $config[$key] = $local[$key]
            $applied.Add([string]$key)
        }
    }

    $culture = [Globalization.CultureInfo]::InvariantCulture
    $times = @{}
    foreach ($key in 'StartAt', 'EndAt') {
        $parsed = [DateTime]::MinValue
        if (-not [DateTime]::TryParseExact([string]$config[$key], 'HH:mm', $culture, [Globalization.DateTimeStyles]::None, [ref]$parsed)) {
            throw "Config value $key='$($config[$key])' must use HH:mm (for example 09:00)."
        }
        $times[$key] = $parsed.TimeOfDay
    }
    if ($times['EndAt'] -le $times['StartAt']) { throw "Config EndAt ($($config.EndAt)) must be later than StartAt ($($config.StartAt))." }
    foreach ($key in 'ScheduleIntervalMinutes', 'MaxTurnsPerRun', 'MaxRunsPerDay', 'RetryDelayMinutes', 'MaxConsecutiveErrors', 'RecheckMinutes', 'LogRetentionDays') {
        $value = 0
        if (-not [int]::TryParse([string]$config[$key], [ref]$value) -or $value -lt 1) {
            throw "Config value $key='$($config[$key])' must be a positive integer."
        }
        $config[$key] = $value
    }

    $config['LocalOverrides'] = @($applied)
    $config['LocalConfigPresent'] = (Test-Path -LiteralPath $localPath)
    return $config
}

# ---------------------------------------------------------------------------
# Runtime state (Git-ignored; written only by the runner and control scripts)
# ---------------------------------------------------------------------------

# Exact repository-relative paths of runtime files. They are listed in .gitignore
# and must never be tracked. Classification treats them as RUNTIME defensively,
# even in an old clone where one is still tracked.
$script:RuntimeExactPaths = @(
    '.autonomous-dev/RUN_STATE.md',
    '.autonomous-dev/RUN_COUNTER.json',
    '.autonomous-dev/RUNNING.lock',
    '.autonomous-dev/STOP',
    '.autonomous-dev/RUNNER_EVENTS.md',
    '.autonomous-dev/WORKTREE_OWNERSHIP.json',
    'autonomous/config.local.psd1'
)

# Development records maintained by Claude Code sessions. An uncommitted change to
# one of these is treated as an autonomous record change only while its content
# hash still matches the ownership manifest written by the runner right after the
# Claude run. Any later edit (or a change that existed before the run) is a user change.
$script:RecordExactPaths = @(
    '.autonomous-dev/PROGRESS.md',
    '.autonomous-dev/TASKS.md',
    '.autonomous-dev/BLOCKERS.md',
    '.autonomous-dev/DECISIONS.md',
    '.autonomous-dev/DAILY_REPORT.md'
)

function Get-AutonomousRuntimePaths { return $script:RuntimeExactPaths }

function ConvertTo-RepoPath([string]$Path) { return ($Path -replace '\\', '/').TrimStart('/') }

function Test-RuntimePath([string]$Path) {
    $p = ConvertTo-RepoPath $Path
    if ($script:RuntimeExactPaths -contains $p) { return $true }
    if ($p -like '.autonomous-dev/logs/*' -and $p -ne '.autonomous-dev/logs/README.md') { return $true }
    return $false
}

function Test-AutonomousRecordPath([string]$Path) {
    $p = ConvertTo-RepoPath $Path
    if ($script:RecordExactPaths -contains $p) { return $true }
    if ($p -like '.autonomous-dev/reviews/*') { return $true }
    return $false
}

function Get-AutonomousStatePaths([string]$ProjectRoot) {
    $stateDir = Join-Path $ProjectRoot '.autonomous-dev'
    return [pscustomobject]@{
        StateDir      = $stateDir
        LogsDir       = Join-Path $stateDir 'logs'
        Stop          = Join-Path $stateDir 'STOP'
        Lock          = Join-Path $stateDir 'RUNNING.lock'
        RunState      = Join-Path $stateDir 'RUN_STATE.md'
        RunCounter    = Join-Path $stateDir 'RUN_COUNTER.json'
        RunnerEvents  = Join-Path $stateDir 'RUNNER_EVENTS.md'
        Ownership     = Join-Path $stateDir 'WORKTREE_OWNERSHIP.json'
    }
}

function Write-RunState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string]$State,
        [string]$Details = '',
        [hashtable]$Config
    )
    $paths = Get-AutonomousStatePaths $ProjectRoot
    New-Item -ItemType Directory -Force -Path $paths.StateDir | Out-Null
    $window = if ($null -ne $Config) { "$($Config.StartAt)-$($Config.EndAt)" } else { 'unknown' }
    $overrides = if ($null -ne $Config -and @($Config.LocalOverrides).Count -gt 0) { ($Config.LocalOverrides -join ', ') } else { 'none' }
    @"
# RUN_STATE (runtime file — Git-ignored, rewritten by the runner)

- State: $State
- Updated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
- ProjectRoot: $ProjectRoot
- RunnerPID: $PID
- WorkWindow: $window
- LocalConfigOverrides: $overrides
- Details: $Details
- StopSwitch: $(if (Test-Path -LiteralPath $paths.Stop) { 'PRESENT' } else { 'ABSENT' })
"@ | Set-Content -LiteralPath $paths.RunState -Encoding utf8
}

function Add-RunnerEvent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string]$Message
    )
    $paths = Get-AutonomousStatePaths $ProjectRoot
    New-Item -ItemType Directory -Force -Path $paths.StateDir | Out-Null
    if (-not (Test-Path -LiteralPath $paths.RunnerEvents)) {
        "# RUNNER_EVENTS (runtime file — Git-ignored)`n`nRunner-level events (preflight blockers, limits, stops). Development records stay in BLOCKERS.md / DAILY_REPORT.md." |
            Set-Content -LiteralPath $paths.RunnerEvents -Encoding utf8
    }
    Add-Content -LiteralPath $paths.RunnerEvents -Value "- $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') — $Message" -Encoding utf8
}

function Set-RunCounter {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][datetime]$Date, [Parameter(Mandatory)][int]$Count)
    $paths = Get-AutonomousStatePaths $ProjectRoot
    @{ date = $Date.ToString('yyyy-MM-dd'); count = $Count } | ConvertTo-Json | Set-Content -LiteralPath $paths.RunCounter -Encoding utf8
}

# ---------------------------------------------------------------------------
# Git worktree classification
# ---------------------------------------------------------------------------

function Invoke-GitText {
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][string[]]$GitArgs, [switch]$AllowFailure)
    $previous = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
        $output = & git -C $ProjectRoot @GitArgs 2>&1
        $code = $LASTEXITCODE
    } finally {
        [Console]::OutputEncoding = $previous
    }
    $text = (@($output) | ForEach-Object { [string]$_ }) -join "`n"
    if ($code -ne 0 -and -not $AllowFailure) { throw "git $($GitArgs -join ' ') failed (exit=$code): $text" }
    return [pscustomobject]@{ ExitCode = $code; Text = $text.Trim() }
}

# Returns every non-ignored changed path (tracked modifications, staged changes,
# deletions and untracked files) relative to the repository root.
function Get-GitDirtyPaths {
    param([Parameter(Mandatory)][string]$ProjectRoot)
    $previous = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
        $raw = & git -C $ProjectRoot -c core.quotepath=off status --porcelain=v1 -z --untracked-files=all 2>$null
        $code = $LASTEXITCODE
    } finally {
        [Console]::OutputEncoding = $previous
    }
    if ($code -ne 0) { throw "git status failed in $ProjectRoot (exit=$code)." }
    $tokens = @(((@($raw) | ForEach-Object { [string]$_ }) -join "`n") -split "`0" | Where-Object { $_ -ne '' })
    $paths = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $tokens.Count; $i++) {
        $token = $tokens[$i]
        if ($token.Length -lt 4) { continue }
        $xy = $token.Substring(0, 2)
        $paths.Add((ConvertTo-RepoPath $token.Substring(3)))
        if ($xy[0] -in @('R', 'C')) { $i++ }   # skip the rename/copy source path
    }
    # Emit paths one by one (callers wrap with @()); `return ,@()` would make foreach see one array item.
    return @($paths | Select-Object -Unique)
}

function Get-WorktreeFileHash([string]$ProjectRoot, [string]$RepoPath) {
    $full = Join-Path $ProjectRoot $RepoPath
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { return 'DELETED' }
    return (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash
}

# Snapshot of non-runtime dirty paths and their content hashes.
function Get-WorktreeSnapshot {
    param([Parameter(Mandatory)][string]$ProjectRoot)
    $snapshot = @{}
    foreach ($path in @(Get-GitDirtyPaths -ProjectRoot $ProjectRoot)) {
        if (Test-RuntimePath $path) { continue }
        $snapshot[$path] = Get-WorktreeFileHash $ProjectRoot $path
    }
    return $snapshot
}

function Read-WorktreeOwnership {
    param([Parameter(Mandatory)][string]$ProjectRoot)
    $path = (Get-AutonomousStatePaths $ProjectRoot).Ownership
    if (-not (Test-Path -LiteralPath $path)) { return @{} }
    try {
        $data = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -AsHashtable
        if ($null -eq $data -or -not $data.ContainsKey('files') -or $null -eq $data['files']) { return @{} }
        $files = @{}
        foreach ($key in $data['files'].Keys) { $files[[string]$key] = [string]$data['files'][$key] }
        return $files
    } catch {
        # A corrupt manifest must never widen what is treated as autonomous: fall back to "nothing owned".
        return @{}
    }
}

# Called by the runner right after a Claude run. A dirty path becomes
# autonomous-owned only if it was clean before the run, or was already owned and
# unchanged since. Files that were user-dirty before the run never become owned.
# Since T-014 this covers every non-runtime path (records, code, docs, assets), so
# work left uncommitted by an interrupted run can be carried into its task branch
# instead of blocking the runner as a "user change" (T-009-BLOCK-001). Any later
# edit changes the hash and makes the path a protected user change again.
#
# $PreviousOwned is the manifest as it was when $Before was taken (the runner passes it). During a run,
# prepare-task-branch may carry/merge an owned file across a branch switch and re-record its new hash
# (Set-WorktreeOwnershipEntries). Comparing $Before with that re-recorded hash dropped the file and the next
# run stopped on its own records as "user changes" (2026-12-10, T-030). A path stays owned when it was owned
# at the start of the run, or when the manifest's current entry matches the file exactly (re-recorded by this
# module and untouched since); a user edit changes the hash and still makes it a protected user change.
function Update-WorktreeOwnership {
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][hashtable]$Before,
        [hashtable]$PreviousOwned
    )
    $current = Read-WorktreeOwnership -ProjectRoot $ProjectRoot
    $previousOwned = if ($null -ne $PreviousOwned) { $PreviousOwned } else { $current }
    $after = Get-WorktreeSnapshot -ProjectRoot $ProjectRoot
    $owned = [ordered]@{}
    foreach ($path in ($after.Keys | Sort-Object)) {
        $wasDirty = $Before.ContainsKey($path)
        $wasOwned = $wasDirty -and $previousOwned.ContainsKey($path) -and $previousOwned[$path] -eq $Before[$path]
        $reRecorded = $current.ContainsKey($path) -and $current[$path] -eq $after[$path]
        if (-not $wasDirty -or $wasOwned -or $reRecorded) { $owned[$path] = $after[$path] }
    }
    $manifestPath = (Get-AutonomousStatePaths $ProjectRoot).Ownership
    [ordered]@{
        version = 1
        updated = (Get-Date -Format o)
        note    = 'Runtime file (Git-ignored). Uncommitted changes made by autonomous Claude runs (records and other files), with content hashes.'
        files   = $owned
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifestPath -Encoding utf8
    return $owned
}

function Get-WorktreeClassification {
    param([Parameter(Mandatory)][string]$ProjectRoot)
    $owned = Read-WorktreeOwnership -ProjectRoot $ProjectRoot
    $runtime = [System.Collections.Generic.List[string]]::new()
    $records = [System.Collections.Generic.List[string]]::new()
    $changes = [System.Collections.Generic.List[string]]::new()
    $user = [System.Collections.Generic.List[string]]::new()
    foreach ($path in @(Get-GitDirtyPaths -ProjectRoot $ProjectRoot)) {
        if (Test-RuntimePath $path) { $runtime.Add($path); continue }
        if ($owned.ContainsKey($path) -and $owned[$path] -eq (Get-WorktreeFileHash $ProjectRoot $path)) {
            if (Test-AutonomousRecordPath $path) { $records.Add($path) } else { $changes.Add($path) }
            continue
        }
        $user.Add($path)
    }
    $state = if ($user.Count -gt 0) { 'USER_CHANGES' }
             elseif ($changes.Count -gt 0) { 'AUTONOMOUS_CHANGES' }
             elseif ($records.Count -gt 0) { 'AUTONOMOUS_RECORDS_ONLY' }
             else { 'CLEAN' }
    return [pscustomobject]@{
        State             = $state
        Runtime           = @($runtime)
        AutonomousRecords = @($records)
        AutonomousChanges = @($changes)
        UserChanges       = @($user)
    }
}

# Runtime files added or modified between BaseRef and HEAD. Deletions are allowed:
# untracking a legacy runtime file (e.g. RUN_STATE.md in v0.6.2) is the intended migration.
function Get-PublishBlockedRuntimeFiles {
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][string]$BaseRef)
    $diff = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('-c', 'core.quotepath=off', 'diff', '--name-only', '--diff-filter=ACMRT', "$BaseRef...HEAD")
    return @($diff.Text -split "`n" | Where-Object { $_ -and (Test-RuntimePath $_) })
}

# ---------------------------------------------------------------------------
# GitHub main branch protection (read-only, fail closed)
# ---------------------------------------------------------------------------

function Invoke-GhCapture {
    param([Parameter(Mandatory)][string[]]$GhArgs)
    $global:LASTEXITCODE = 0
    $output = & gh @GhArgs 2>&1
    $code = $LASTEXITCODE
    $text = (@($output) | ForEach-Object { [string]$_ }) -join "`n"
    return [pscustomobject]@{ ExitCode = $code; Text = $text.Trim() }
}

# Pure evaluation, separated for tests.
#   $Classic: @{ Status = 'OK'|'NOT_PROTECTED'|'ERROR'; Data = <protection object or $null> }
#   $Rules:   @{ Status = 'OK'|'ERROR'; Data = <array of active branch rules> }
# Required (user decision 2026-12-08): PR required, required status check, force push blocked.
# Recommended (warn only): branch deletion blocked, administrators cannot bypass.
function Test-MainProtectionData {
    param(
        [Parameter(Mandatory)][hashtable]$Classic,
        [Parameter(Mandatory)][hashtable]$Rules,
        [Parameter(Mandatory)][string]$RequiredCheck
    )
    $missing = [System.Collections.Generic.List[string]]::new()
    $warnings = [System.Collections.Generic.List[string]]::new()
    $errors = [System.Collections.Generic.List[string]]::new()

    if ($Classic.Status -eq 'ERROR') { $errors.Add('Classic branch protection could not be read (permission or API error).') }
    if ($Rules.Status -eq 'ERROR') { $errors.Add('Repository rulesets for main could not be read (permission or API error).') }
    if ($errors.Count -gt 0) {
        return [pscustomobject]@{ Result = 'UNVERIFIABLE'; Missing = @(); Warnings = @(); Errors = @($errors) }
    }

    # NB: PowerShell variables are case-insensitive; do not reuse the name of the [hashtable]$Classic parameter.
    $classicData = if ($Classic.Status -eq 'OK') { $Classic.Data } else { $null }
    $ruleList = @($Rules.Data | Where-Object { $null -ne $_ })
    $ruleTypes = @($ruleList | ForEach-Object { [string]$_.type })

    if ($null -eq $classicData -and $ruleList.Count -eq 0) {
        return [pscustomobject]@{ Result = 'NOT_CONFIGURED'; Missing = @('pull_request', "required_status_check:$RequiredCheck", 'force_push_blocked'); Warnings = @(); Errors = @() }
    }

    function Get-Prop($Object, [string]$Name) {
        if ($null -eq $Object) { return $null }
        if ($Object -is [System.Collections.IDictionary]) { if ($Object.Contains($Name)) { return $Object[$Name] } else { return $null } }
        $prop = $Object.PSObject.Properties[$Name]
        if ($null -eq $prop) { return $null }
        return $prop.Value
    }

    # 1. Pull request required
    $prRequired = ($null -ne (Get-Prop $classicData 'required_pull_request_reviews')) -or ($ruleTypes -contains 'pull_request')
    if (-not $prRequired) { $missing.Add('pull_request') }

    # 2. Required status check
    $contexts = [System.Collections.Generic.List[string]]::new()
    $rsc = Get-Prop $classicData 'required_status_checks'
    foreach ($c in @(Get-Prop $rsc 'contexts')) { if ($null -ne $c) { $contexts.Add([string]$c) } }
    foreach ($c in @(Get-Prop $rsc 'checks')) { if ($null -ne $c) { $contexts.Add([string](Get-Prop $c 'context')) } }
    foreach ($rule in @($ruleList | Where-Object { [string]$_.type -eq 'required_status_checks' })) {
        foreach ($c in @(Get-Prop (Get-Prop $rule 'parameters') 'required_status_checks')) {
            if ($null -ne $c) { $contexts.Add([string](Get-Prop $c 'context')) }
        }
    }
    if ($contexts -notcontains $RequiredCheck) { $missing.Add("required_status_check:$RequiredCheck") }

    # 3. Force push blocked
    $classicForceAllowed = $true
    if ($null -ne $classicData) {
        $afp = Get-Prop $classicData 'allow_force_pushes'
        $classicForceAllowed = [bool](Get-Prop $afp 'enabled')
    }
    $forceBlocked = ($null -ne $classicData -and -not $classicForceAllowed) -or ($ruleTypes -contains 'non_fast_forward')
    if (-not $forceBlocked) { $missing.Add('force_push_blocked') }

    # Recommended settings (do not block)
    $deletionBlocked = ($null -ne $classicData -and -not [bool](Get-Prop (Get-Prop $classicData 'allow_deletions') 'enabled')) -or ($ruleTypes -contains 'deletion')
    if (-not $deletionBlocked) { $warnings.Add('Branch deletion of main is not blocked (recommended).') }
    if ($null -ne $classicData) {
        if (-not [bool](Get-Prop (Get-Prop $classicData 'enforce_admins') 'enabled')) { $warnings.Add('Classic protection does not include administrators (recommended: enable "Do not allow bypassing the above settings").') }
    }
    if ($ruleList.Count -gt 0) { $warnings.Add('Ruleset bypass lists cannot be read with this check; confirm in GitHub Settings > Rules that no bypass actor is configured.') }

    $result = if ($missing.Count -eq 0) { 'VERIFIED' } else { 'INCOMPLETE' }
    return [pscustomobject]@{ Result = $result; Missing = @($missing); Warnings = @($warnings); Errors = @() }
}

function Get-MainProtectionStatus {
    param(
        [Parameter(Mandatory)][string]$BaseBranch,
        [Parameter(Mandatory)][string]$RequiredCheck
    )
    $classic = @{ Status = 'ERROR'; Data = $null }
    $response = Invoke-GhCapture @('api', '-H', 'Accept: application/vnd.github+json', "repos/{owner}/{repo}/branches/$BaseBranch/protection")
    if ($response.ExitCode -eq 0) {
        try { $classic = @{ Status = 'OK'; Data = ($response.Text | ConvertFrom-Json) } } catch { $classic = @{ Status = 'ERROR'; Data = $null } }
    } elseif ($response.Text -match 'Branch not protected' -and $response.Text -match 'HTTP 404') {
        $classic = @{ Status = 'NOT_PROTECTED'; Data = $null }
    }

    $rules = @{ Status = 'ERROR'; Data = @() }
    $response = Invoke-GhCapture @('api', '-H', 'Accept: application/vnd.github+json', "repos/{owner}/{repo}/rules/branches/$BaseBranch")
    if ($response.ExitCode -eq 0) {
        try {
            $parsed = if ([string]::IsNullOrWhiteSpace($response.Text)) { @() } else { @($response.Text | ConvertFrom-Json) }
            $rules = @{ Status = 'OK'; Data = $parsed }
        } catch { $rules = @{ Status = 'ERROR'; Data = @() } }
    }

    return Test-MainProtectionData -Classic $classic -Rules $rules -RequiredCheck $RequiredCheck
}

function Format-MainProtectionReport($Status) {
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("MAIN_PROTECTION=$($Status.Result)")
    foreach ($m in @($Status.Missing)) { $lines.Add("MISSING=$m") }
    foreach ($e in @($Status.Errors)) { $lines.Add("ERROR=$e") }
    foreach ($w in @($Status.Warnings)) { $lines.Add("WARNING=$w") }
    return @($lines)
}

# Merge gate: anything except VERIFIED stops the merge.
function Assert-MainProtectionForMerge {
    param([Parameter(Mandatory)][string]$BaseBranch, [Parameter(Mandatory)][string]$RequiredCheck)
    $status = Get-MainProtectionStatus -BaseBranch $BaseBranch -RequiredCheck $RequiredCheck
    if ($status.Result -ne 'VERIFIED') {
        $detail = (@($status.Missing) + @($status.Errors)) -join '; '
        throw "Merge denied: main branch protection is $($status.Result) ($detail). Configure it in GitHub (docs/16 §14.5) or grant read access; no bypass was attempted."
    }
    return $status
}

# `gh pr view --json state` reports a merged pull request as MERGED (not CLOSED).
# A closed-but-unmerged PR has an empty mergedAt and must not count as merged.
function Test-PullRequestMerged($Pr) {
    if ($null -eq $Pr) { return $false }
    $state = [string]$Pr.state
    $mergedAt = [string]$Pr.mergedAt
    return ($state -eq 'MERGED') -or ($state -eq 'CLOSED' -and -not [string]::IsNullOrWhiteSpace($mergedAt))
}

function Get-MainCiStatus {
    param([Parameter(Mandatory)][string]$BaseBranch)
    $response = Invoke-GhCapture @('run', 'list', '--branch', $BaseBranch, '--workflow', 'ci.yml', '--limit', '1', '--json', 'status,conclusion,headSha')
    if ($response.ExitCode -ne 0) { return 'UNKNOWN' }
    try { $runs = @($response.Text | ConvertFrom-Json) } catch { return 'UNKNOWN' }
    if ($runs.Count -eq 0) { return 'NONE' }
    if ([string]$runs[0].status -ne 'completed') { return 'PENDING' }
    if ([string]$runs[0].conclusion -eq 'success') { return 'SUCCESS' }
    return "FAILURE($($runs[0].conclusion))"
}

# ---------------------------------------------------------------------------
# Guarded transition to the task branch
# ---------------------------------------------------------------------------

# Never stages, commits, stashes, discards, deletes or force-updates anything.
# Autonomous-owned record changes are carried across `git switch`; if Git refuses
# because of a conflict, nothing is changed and the result is STOP_*.
# True when $Branch is checked out in a worktree other than $ProjectRoot (git refuses to switch to it there).
function Test-BranchCheckedOutElsewhere {
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][string]$Branch)
    $here = ([IO.Path]::GetFullPath((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--show-toplevel')).Text) -replace '\\', '/').TrimEnd('/')
    $list = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('worktree', 'list', '--porcelain')).Text -split '\r?\n'
    $path = $null
    foreach ($line in $list) {
        if ($line -like 'worktree *') { $path = ([IO.Path]::GetFullPath($line.Substring(9)) -replace '\\', '/').TrimEnd('/') }
        elseif ($line -eq "branch refs/heads/$Branch" -and $null -ne $path -and $path -ne $here) { return $true }
    }
    return $false
}

# Head commit of a merged pull request whose head branch is $Branch, or $null (not merged / gh unavailable).
# A squash-merged task branch must never be resumed: its commits are not ancestors of main, so new work on it
# cannot be pushed without force (T-022-BLOCK-001).
function Get-MergedPullRequestHead {
    param([Parameter(Mandatory)][string]$Branch)
    try {
        $json = & gh pr list --head $Branch --state merged --json 'number,headRefOid' --limit 1 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
        $items = @(($json -join "`n") | ConvertFrom-Json)
        if ($items.Count -eq 0) { return $null }
        return [pscustomobject]@{ Number = [int]$items[0].number; HeadOid = [string]$items[0].headRefOid }
    } catch { return $null }
}

# Raw stdout bytes of a git command (no text decoding / newline conversion), or $null on failure.
function Invoke-GitBytes {
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][string[]]$GitArgs, [int[]]$OkExitCodes = @(0))
    $psi = [Diagnostics.ProcessStartInfo]::new('git')
    foreach ($a in @('-C', $ProjectRoot) + $GitArgs) { $psi.ArgumentList.Add($a) }
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
    $proc = [Diagnostics.Process]::Start($psi)
    $errTask = $proc.StandardError.ReadToEndAsync()
    $ms = [IO.MemoryStream]::new()
    $proc.StandardOutput.BaseStream.CopyTo($ms)
    $proc.WaitForExit(); $null = $errTask.Result
    return [pscustomobject]@{ ExitCode = $proc.ExitCode; Bytes = $ms.ToArray() }
}

# Record new content hashes for paths this module itself wrote (merged carried records); never widens to other paths.
function Set-WorktreeOwnershipEntries {
    param([Parameter(Mandatory)][string]$ProjectRoot, [Parameter(Mandatory)][string[]]$Paths)
    $owned = Read-WorktreeOwnership -ProjectRoot $ProjectRoot
    foreach ($path in $Paths) { $owned[$path] = Get-WorktreeFileHash $ProjectRoot $path }
    $sorted = [ordered]@{}
    foreach ($k in ($owned.Keys | Sort-Object)) { $sorted[$k] = $owned[$k] }
    [ordered]@{
        version = 1
        updated = (Get-Date -Format o)
        note    = 'Runtime file (Git-ignored). Uncommitted changes made by autonomous Claude runs (records and other files), with content hashes.'
        files   = $sorted
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Get-AutonomousStatePaths $ProjectRoot).Ownership -Encoding utf8
}

# What the runner does after one bounded Claude run (pure; covered by the runner regression tests, T-030).
#   NEXT: DONE -> start the next fresh task session at once.
#   WAIT: STOP_BLOCKED / usage or rate limit -> RecheckMinutes; WAIT_UNTIL -> until then (capped at RecheckMinutes);
#         CLI error or missing status marker -> RetryDelayMinutes, until MaxConsecutiveErrors in a row.
#   EXIT: STOP_NO_TASKS (NO_TASKS) or too many consecutive errors (ERROR_STOP); Task Scheduler starts a new runner
#         at the next trigger.
# A valid status marker with exit code 0 wins over limit wording in the output (a task may write about limits).
function Get-RunOutcome {
    param(
        [AllowEmptyString()][string]$OutputText,
        [int]$ExitCode,
        [int]$ConsecutiveErrors,
        [int]$ConsecutiveMissingMarkers,
        [Parameter(Mandatory)]$Config,
        [datetime]$Now = (Get-Date)
    )
    $recheck = [int]$Config.RecheckMinutes
    $o = [ordered]@{ Action = ''; Minutes = 0; Reason = ''; State = ''; Status = ''; Report = ''; ConsecutiveErrors = $ConsecutiveErrors; ConsecutiveMissingMarkers = $ConsecutiveMissingMarkers }
    $marker = [regex]::Match([string]$OutputText, '(?m)^AUTONOMOUS_STATUS:\s*(DONE|STOP_BLOCKED|STOP_NO_TASKS|WAIT_UNTIL=([^\r\n]+))\s*$')
    $limitDetected = [string]$OutputText -match '(?i)(usage limit|rate limit|limit reached|5-hour limit|weekly limit|resets at|quota exceeded)'
    if ($marker.Success -and $ExitCode -eq 0) {
        $status = $marker.Groups[1].Value.Trim()
        $o.Status = $status; $o.ConsecutiveErrors = 0; $o.ConsecutiveMissingMarkers = 0
        if ($status -eq 'DONE') { $o.Action = 'NEXT' }
        elseif ($status -eq 'STOP_NO_TASKS') { $o.Action = 'EXIT'; $o.State = 'NO_TASKS'; $o.Reason = 'No executable task in TASKS.md; scheduler will recheck later.'; $o.Report = 'No executable task; this runner exited.' }
        elseif ($status -eq 'STOP_BLOCKED') { $o.Action = 'WAIT'; $o.Minutes = $recheck; $o.Reason = 'All remaining tasks currently blocked' }
        else {
            $whenText = $marker.Groups[2].Value.Trim()
            $when = [DateTimeOffset]::MinValue
            $minutes = $recheck
            if ([DateTimeOffset]::TryParse($whenText, [ref]$when)) {
                $minutes = [Math]::Min($recheck, [Math]::Max(1, [int][Math]::Ceiling(($when.LocalDateTime - $Now).TotalMinutes)))
            }
            $o.Action = 'WAIT'; $o.Minutes = $minutes; $o.Reason = "WAIT_UNTIL=$whenText"
        }
        return [pscustomobject]$o
    }
    if ($limitDetected) {
        $o.Action = 'WAIT'; $o.Minutes = $recheck; $o.Reason = 'Claude usage/rate limit'
        $o.Report = 'Claude usage/rate limit detected. Waiting before re-check; no limit circumvention attempted.'
        return [pscustomobject]$o
    }
    $o.ConsecutiveErrors = $ConsecutiveErrors + 1
    if (-not $marker.Success) { $o.ConsecutiveMissingMarkers = $ConsecutiveMissingMarkers + 1 }
    $o.Report = "run={run} failed or lacked a valid status marker; exitCode=$ExitCode; consecutiveErrors=$($o.ConsecutiveErrors). See {log}"
    $max = [int]$Config.MaxConsecutiveErrors
    if ($o.ConsecutiveErrors -ge $max -or $o.ConsecutiveMissingMarkers -ge $max) {
        $o.Action = 'EXIT'; $o.State = 'ERROR_STOP'; $o.Reason = 'Consecutive CLI errors or missing status markers reached configured limit.'
    } else {
        $o.Action = 'WAIT'; $o.Minutes = [int]$Config.RetryDelayMinutes; $o.Reason = 'Retrying after CLI error or missing status marker'
    }
    return [pscustomobject]$o
}

# 3-way text merge used when carrying or replaying files. Line endings are normalized to LF for the merge and
# the result takes the style of "ours": a working copy rewritten with LF must not turn every line into one
# whole-file conflict (on 2026-12-10 a --union merge of such a TASKS.md duplicated the entire file, T-030).
# With -AllowAdditionUnion (autonomous records only), a conflict is resolved only when both sides purely added
# lines at the same place (empty base part): both additions are kept, ours first. Any other conflict fails.
function Merge-TextThreeWay {
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [byte[]]$Ours = @(), [byte[]]$Base = @(), [byte[]]$Theirs = @(),
        [switch]$AllowAdditionUnion
    )
    $enc = [Text.UTF8Encoding]::new($false)
    $norm = {
        param([byte[]]$b)
        if ($null -eq $b) { return '' }
        $t = $enc.GetString($b)
        if ($t.Length -gt 0 -and $t[0] -eq [char]0xFEFF) { $t = $t.Substring(1) }
        return $t.Replace("`r`n", "`n")
    }
    $oursRaw = if ($null -ne $Ours) { $enc.GetString($Ours) } else { '' }
    $crlfCount = ([regex]::Matches($oursRaw, "`r`n")).Count
    $lfCount = ([regex]::Matches($oursRaw, "`n")).Count - $crlfCount
    $useCrlf = $crlfCount -gt $lfCount
    $bom = $null -ne $Ours -and $Ours.Length -ge 3 -and $Ours[0] -eq 0xEF -and $Ours[1] -eq 0xBB -and $Ours[2] -eq 0xBF
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("mu-merge-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $files = @{}
        foreach ($pair in @(@('ours', $Ours), @('base', $Base), @('theirs', $Theirs))) {
            $f = Join-Path $tmp $pair[0]
            [IO.File]::WriteAllText($f, (& $norm $pair[1]), $enc)
            $files[$pair[0]] = $f
        }
        $r = Invoke-GitBytes -ProjectRoot $ProjectRoot -GitArgs @('merge-file', '-p', '--diff3', '-L', 'ours', '-L', 'base', '-L', 'theirs', $files['ours'], $files['base'], $files['theirs'])
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    if ($r.ExitCode -lt 0 -or $r.ExitCode -ge 128) { return [pscustomobject]@{ Ok = $false; Bytes = $null; Reason = "git merge-file failed (exit=$($r.ExitCode))." } }
    $text = $enc.GetString($r.Bytes)
    if ($r.ExitCode -gt 0) {
        if (-not $AllowAdditionUnion) { return [pscustomobject]@{ Ok = $false; Bytes = $null; Reason = "$($r.ExitCode) conflicting change(s)." } }
        $out = [System.Text.StringBuilder]::new()
        $state = 'normal'; $oursBuf = [System.Text.StringBuilder]::new(); $theirsBuf = [System.Text.StringBuilder]::new()
        foreach ($line in [regex]::Split($text, '(?<=\n)')) {
            if ($line -eq '') { continue }
            $bare = $line.TrimEnd("`n")
            switch ($state) {
                'normal' { if ($bare -eq '<<<<<<< ours') { $state = 'ours'; [void]$oursBuf.Clear(); [void]$theirsBuf.Clear() } else { [void]$out.Append($line) } }
                'ours' { if ($bare -eq '||||||| base') { $state = 'base' } else { [void]$oursBuf.Append($line) } }
                'base' {
                    if ($bare -eq '=======') { $state = 'theirs' }
                    else { return [pscustomobject]@{ Ok = $false; Bytes = $null; Reason = 'both sides changed the same existing lines (not a pure addition).' } }
                }
                'theirs' {
                    if ($bare -eq '>>>>>>> theirs') { [void]$out.Append($oursBuf.ToString()); [void]$out.Append($theirsBuf.ToString()); $state = 'normal' }
                    else { [void]$theirsBuf.Append($line) }
                }
            }
        }
        if ($state -ne 'normal') { return [pscustomobject]@{ Ok = $false; Bytes = $null; Reason = 'unparseable conflict markers.' } }
        $text = $out.ToString()
    }
    if ($useCrlf) { $text = $text.Replace("`n", "`r`n") }
    $bytes = $enc.GetBytes($text)
    if ($bom) { $bytes = [byte[]](@(0xEF, 0xBB, 0xBF) + $bytes) }
    return [pscustomobject]@{ Ok = $true; Bytes = [byte[]]$bytes; Reason = '' }
}

# git switch that carries autonomous-owned uncommitted files. If Git refuses because an owned file also changed
# between HEAD and the target (T-011-BLOCK-001: BLOCKERS.md edited on an old branch), each such file is merged
# 3-way (base = HEAD, ours = working copy, theirs = target) with Merge-TextThreeWay (records may keep both sides'
# pure additions; other files must merge without conflict). Only when every merge succeeds:
# the working copies are backed up under .autonomous-dev/logs/, set to HEAD, the switch is retried, and the merged
# content is written. Any conflict or failure leaves the working tree exactly as it was. Never stashes/resets.
function Invoke-SwitchCarryingOwned {
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string[]]$SwitchArgs,
        [Parameter(Mandatory)][string]$TargetRef,
        [string[]]$OwnedPaths = @()
    )
    $first = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs $SwitchArgs -AllowFailure
    if ($first.ExitCode -eq 0) { return [pscustomobject]@{ ExitCode = 0; Text = $first.Text; Merged = @() } }
    $fail = { param([string]$Why) [pscustomobject]@{ ExitCode = 1; Text = "$($first.Text) | $Why"; Merged = @() } }
    $plan = [System.Collections.Generic.List[object]]::new()
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("mu-carry-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        foreach ($path in $OwnedPaths) {
            $headId = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--verify', '--quiet', "HEAD:$path") -AllowFailure
            $targetId = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--verify', '--quiet', "${TargetRef}:$path") -AllowFailure
            if ($headId.ExitCode -eq 0 -and $targetId.ExitCode -eq 0 -and $headId.Text -eq $targetId.Text) { continue }   # Git carries it as is
            $full = Join-Path $ProjectRoot $path
            if ($headId.ExitCode -ne 0 -or $targetId.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $full -PathType Leaf)) {
                return (& $fail "$path is new, deleted or absent on one side; not merged automatically.")
            }
            $base = Invoke-GitBytes -ProjectRoot $ProjectRoot -GitArgs @('cat-file', '--filters', "HEAD:$path")
            $theirs = Invoke-GitBytes -ProjectRoot $ProjectRoot -GitArgs @('cat-file', '--filters', "${TargetRef}:$path")
            if ($base.ExitCode -ne 0 -or $theirs.ExitCode -ne 0) { return (& $fail "could not read $path from HEAD or $TargetRef.") }
            $ours = [IO.File]::ReadAllBytes($full)
            # Records (append-mostly logs) may keep both sides' additions at the same place; other files must merge cleanly.
            $merge = Merge-TextThreeWay -ProjectRoot $ProjectRoot -Ours $ours -Base $base.Bytes -Theirs $theirs.Bytes -AllowAdditionUnion:(Test-AutonomousRecordPath $path)
            if (-not $merge.Ok) { return (& $fail "$path cannot be carried to ${TargetRef}: $($merge.Reason) Nothing was changed.") }
            $plan.Add([pscustomobject]@{ Path = $path; Full = $full; Ours = $ours; Base = [byte[]]$base.Bytes; Merged = [byte[]]$merge.Bytes })
        }
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    if ($plan.Count -eq 0) { return (& $fail 'no autonomous-owned file explains the refusal.') }

    $backup = Join-Path (Join-Path $ProjectRoot '.autonomous-dev/logs') ("carry-" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
    foreach ($item in $plan) {
        $dest = Join-Path $backup $item.Path
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
        [IO.File]::WriteAllBytes($dest, [byte[]]$item.Ours)
    }
    foreach ($item in $plan) { [IO.File]::WriteAllBytes($item.Full, [byte[]]$item.Base) }
    Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('update-index', '-q', '--refresh') -AllowFailure | Out-Null
    $second = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs $SwitchArgs -AllowFailure
    if ($second.ExitCode -ne 0) {
        foreach ($item in $plan) { [IO.File]::WriteAllBytes($item.Full, [byte[]]$item.Ours) }
        return (& $fail "switch still refused after preparing the merge; working copies restored. $($second.Text)")
    }
    foreach ($item in $plan) { [IO.File]::WriteAllBytes($item.Full, [byte[]]$item.Merged) }
    $merged = @($plan | ForEach-Object { $_.Path })
    Set-WorktreeOwnershipEntries -ProjectRoot $ProjectRoot -Paths $merged
    return [pscustomobject]@{ ExitCode = 0; Text = "merged carried files (backup: $backup)"; Merged = $merged }
}

# Replays the commits of $SourceRef that are not in $BaseRef (by patch) onto $BaseRef in a temporary worktree and
# returns the resulting commit. Used when origin/main moved past an open task branch: publish-pr.ps1 only accepts
# branches based on the current origin/main, and merge/force-push are not allowed, so the task stalled
# (T-011-BLOCK-003, 2026-12-10). Conflicts in autonomous records are resolved only when both sides purely added
# lines; any other conflict aborts. The caller's working tree, the source branch and the remote are untouched.
function Invoke-ReplayOntoBase {
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string]$SourceRef,
        [Parameter(Mandatory)][string]$BaseRef
    )
    $fail = { param([string]$Why) [pscustomobject]@{ Ok = $false; Sha = ''; Count = 0; Reason = $Why } }
    $pending = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-list', '--reverse', '--no-merges', $SourceRef, "^$BaseRef")).Text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $inBase = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('cherry', $BaseRef, $SourceRef)).Text -split "`n" | Where-Object { $_ -match '^- ' } | ForEach-Object { $_.Substring(2).Trim() })
    $commits = @($pending | Where-Object { $inBase -notcontains $_ })
    $baseSha = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', $BaseRef)).Text
    if ($commits.Count -eq 0) { return [pscustomobject]@{ Ok = $true; Sha = $baseSha; Count = 0; Reason = '' } }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("mu-replay-" + [guid]::NewGuid().ToString('N'))
    $add = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('worktree', 'add', '--quiet', '--detach', $tmp, $baseSha) -AllowFailure
    if ($add.ExitCode -ne 0) { return (& $fail "could not create a temporary worktree. $($add.Text)") }
    try {
        foreach ($sha in $commits) {
            $pick = Invoke-GitText -ProjectRoot $tmp -GitArgs @('-c', 'core.editor=true', 'cherry-pick', '--allow-empty', '--keep-redundant-commits', $sha) -AllowFailure
            if ($pick.ExitCode -eq 0) { continue }
            $unmerged = @((Invoke-GitText -ProjectRoot $tmp -GitArgs @('diff', '--name-only', '--diff-filter=U')).Text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            if ($unmerged.Count -eq 0) {
                Invoke-GitText -ProjectRoot $tmp -GitArgs @('cherry-pick', '--abort') -AllowFailure | Out-Null
                return (& $fail "cherry-pick of $sha failed without conflicts. $($pick.Text)")
            }
            foreach ($path in $unmerged) {
                if (-not (Test-AutonomousRecordPath $path)) {
                    Invoke-GitText -ProjectRoot $tmp -GitArgs @('cherry-pick', '--abort') -AllowFailure | Out-Null
                    return (& $fail "replaying $sha conflicts in $path, which is not an autonomous record.")
                }
                $stage = @{}
                foreach ($n in 1, 2, 3) {
                    $blob = Invoke-GitBytes -ProjectRoot $tmp -GitArgs @('show', ":${n}:$path")
                    $stage[$n] = if ($blob.ExitCode -eq 0) { [byte[]]$blob.Bytes } else { [byte[]]@() }
                }
                $m = Merge-TextThreeWay -ProjectRoot $tmp -Ours $stage[2] -Base $stage[1] -Theirs $stage[3] -AllowAdditionUnion
                if (-not $m.Ok) {
                    Invoke-GitText -ProjectRoot $tmp -GitArgs @('cherry-pick', '--abort') -AllowFailure | Out-Null
                    return (& $fail "replaying $sha conflicts in ${path}: $($m.Reason)")
                }
                [IO.File]::WriteAllBytes((Join-Path $tmp $path), [byte[]]$m.Bytes)
                Invoke-GitText -ProjectRoot $tmp -GitArgs @('add', '--', $path) | Out-Null
            }
            $cont = Invoke-GitText -ProjectRoot $tmp -GitArgs @('-c', 'core.editor=true', 'cherry-pick', '--continue') -AllowFailure
            if ($cont.ExitCode -ne 0) {
                Invoke-GitText -ProjectRoot $tmp -GitArgs @('cherry-pick', '--abort') -AllowFailure | Out-Null
                return (& $fail "could not continue after resolving records in $sha. $($cont.Text)")
            }
        }
        $newSha = (Invoke-GitText -ProjectRoot $tmp -GitArgs @('rev-parse', 'HEAD')).Text
        return [pscustomobject]@{ Ok = $true; Sha = $newSha; Count = $commits.Count; Reason = '' }
    } finally {
        Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('worktree', 'remove', '--force', $tmp) -AllowFailure | Out-Null
        Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('worktree', 'prune') -AllowFailure | Out-Null
    }
}

# After publish-pr.ps1 opens/updates the PR of a rebuilt branch, close the open PR of the branch it superseded
# (recorded by prepare-task-branch as git config branch.<new>.muSupersedes). Closing is reversible; the old
# branch is neither deleted nor changed. Returns the closed PR numbers.
function Close-SupersededPullRequest {
    param([Parameter(Mandatory)][string]$Branch, [Parameter(Mandatory)][string]$BaseBranch, [Parameter(Mandatory)][int]$NewNumber)
    $old = (& git config --get "branch.$Branch.muSupersedes" 2>$null)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($old)) { return @() }
    $old = ([string]$old).Trim()
    $json = & gh pr list --state open --head $old --base $BaseBranch --json number --limit 5 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $json) { return @() }
    $closed = @()
    foreach ($pr in @(($json -join "`n") | ConvertFrom-Json)) {
        if ([int]$pr.number -eq $NewNumber) { continue }
        & gh pr close ([string]$pr.number) --comment "Superseded by #${NewNumber}: $old was behind $BaseBranch, so prepare-task-branch replayed its commits onto $Branch from the current $BaseBranch. Nothing was force-pushed or deleted; this branch is kept." *> $null
        if ($LASTEXITCODE -eq 0) { $closed += [int]$pr.number }
    }
    return $closed
}

# ---------------------------------------------------------------------------------------------
# Dedicated runner worktree (T-034, ADR-011 addendum).
# Claude runs happen in a git worktree used only by the runner, not in the tree people and tools use
# (2026-12-11: `next dev` in the shared tree wrote AGENTS.md and the runner waited as BLOCKED_USER_CHANGES;
# 2026-12-10: a lost ownership hash did the same). If that worktree still gets changes the runner did not make,
# it is moved aside unchanged ("quarantined": nothing is discarded, stashed or committed; its HEAD is detached so
# its branch stays usable) and a fresh worktree is created from origin/main, so the runner never stalls on it.
# ---------------------------------------------------------------------------------------------
function Get-RunnerWorktreePath {
    param([Parameter(Mandatory)][string]$ControlRoot, $Config)
    $configured = if ($null -ne $Config -and $Config.Contains('RunnerWorktree')) { [string]$Config.RunnerWorktree } else { '' }
    if (-not [string]::IsNullOrWhiteSpace($configured)) {
        if ([IO.Path]::IsPathRooted($configured)) { return [IO.Path]::GetFullPath($configured) }
        return [IO.Path]::GetFullPath((Join-Path $ControlRoot $configured))
    }
    $full = [IO.Path]::GetFullPath($ControlRoot).TrimEnd('\', '/')
    return Join-Path (Split-Path $full -Parent) ((Split-Path $full -Leaf) + '-autonomous')
}

function Get-RegisteredWorktrees {
    param([Parameter(Mandatory)][string]$ControlRoot)
    $list = (Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('worktree', 'list', '--porcelain')).Text -split '\r?\n'
    $out = @()
    foreach ($line in $list) {
        if ($line -like 'worktree *') { $out += (([IO.Path]::GetFullPath($line.Substring(9)) -replace '\\', '/').TrimEnd('/')) }
    }
    return $out
}

function Get-QuarantinedRunnerWorktrees {
    param([Parameter(Mandatory)][string]$ControlRoot, [Parameter(Mandatory)][string]$WorkRoot)
    $prefix = (([IO.Path]::GetFullPath($WorkRoot) -replace '\\', '/').TrimEnd('/')) + '-quarantine-'
    return @(Get-RegisteredWorktrees -ControlRoot $ControlRoot | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })
}

# Makes sure $WorkRoot is a clean-enough runner worktree and returns
#   @{ Ok; WorkRoot; Action = 'READY'|'CREATED'|'QUARANTINED'|'FAILED'; Quarantined; Message }
# Never touches $ControlRoot's working tree; never deletes, resets, stashes or commits anything.
function Initialize-RunnerWorktree {
    param(
        [Parameter(Mandatory)][string]$ControlRoot,
        [Parameter(Mandatory)][string]$WorkRoot,
        [string]$BaseBranch = 'main',
        [datetime]$Now = (Get-Date)
    )
    $norm = { param([string]$p) (([IO.Path]::GetFullPath($p) -replace '\\', '/').TrimEnd('/')) }
    $target = & $norm $WorkRoot
    if ($target -eq (& $norm $ControlRoot)) { return [pscustomobject]@{ Ok = $false; WorkRoot = $WorkRoot; Action = 'FAILED'; Quarantined = ''; Message = 'The runner worktree must not be the control (user) tree.' } }
    $fetch = Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('fetch', '--quiet', 'origin') -AllowFailure
    $baseRef = "refs/remotes/origin/$BaseBranch"
    $hasBase = (Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('rev-parse', '--verify', '--quiet', $baseRef) -AllowFailure).ExitCode -eq 0
    Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('worktree', 'prune') -AllowFailure | Out-Null
    $registered = @(Get-RegisteredWorktrees -ControlRoot $ControlRoot) -contains $target
    $quarantined = ''
    $stamp = $Now.ToString('yyyyMMdd-HHmmss')

    if ($registered) {
        $c = Get-WorktreeClassification -ProjectRoot $WorkRoot
        if ($c.State -ne 'USER_CHANGES') {
            return [pscustomobject]@{ Ok = $true; WorkRoot = $WorkRoot; Action = 'READY'; Quarantined = ''; Message = "Runner worktree ready ($($c.State))." }
        }
        # Changes the runner did not make: keep them exactly as they are, in a quarantined worktree.
        Invoke-GitText -ProjectRoot $WorkRoot -GitArgs @('switch', '--quiet', '--detach') -AllowFailure | Out-Null
        $qPath = "$WorkRoot-quarantine-$stamp"
        $move = Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('worktree', 'move', $WorkRoot, $qPath) -AllowFailure
        if ($move.ExitCode -ne 0) {
            # Typically a file in it is locked (an editor or dev server). Leave it where it is and use a new path.
            $alt = "$WorkRoot-$stamp"
            $made = New-RunnerWorktree -ControlRoot $ControlRoot -Path $alt -BaseRef $baseRef -HasBase $hasBase
            if (-not $made.Ok) { return [pscustomobject]@{ Ok = $false; WorkRoot = $WorkRoot; Action = 'FAILED'; Quarantined = ''; Message = "Runner worktree has unexpected changes ($($c.UserChanges -join ', ')); it could not be moved ($($move.Text)) and a new one could not be created: $($made.Message)" } }
            return [pscustomobject]@{ Ok = $true; WorkRoot = $alt; Action = 'QUARANTINED'; Quarantined = $WorkRoot; Message = "Runner worktree had unexpected changes ($($c.UserChanges -join ', ')); it is locked, so it was left in place unchanged (HEAD detached) and work continues in $alt." }
        }
        $note = "# Quarantined runner worktree`n`n- Time: $($Now.ToString('yyyy-MM-dd HH:mm:ss zzz'))`n- Reason: changes the autonomous runner did not make: $($c.UserChanges -join ', ')`n- Nothing was discarded, stashed or committed. Review and keep or remove this worktree yourself (git worktree remove).`n"
        try { [IO.File]::WriteAllText((Join-Path $qPath 'QUARANTINE.md'), $note, [Text.UTF8Encoding]::new($false)) } catch { }
        $quarantined = $qPath
    } elseif (Test-Path -LiteralPath $WorkRoot) {
        # A directory that is not a registered worktree (e.g. left over): move it aside, never delete it.
        $qPath = "$WorkRoot-quarantine-$stamp"
        try { Move-Item -LiteralPath $WorkRoot -Destination $qPath -ErrorAction Stop; $quarantined = $qPath }
        catch { return [pscustomobject]@{ Ok = $false; WorkRoot = $WorkRoot; Action = 'FAILED'; Quarantined = ''; Message = "$WorkRoot exists but is not a worktree and could not be moved aside: $($_.Exception.Message)" } }
    }
    $made = New-RunnerWorktree -ControlRoot $ControlRoot -Path $WorkRoot -BaseRef $baseRef -HasBase $hasBase
    if (-not $made.Ok) { return [pscustomobject]@{ Ok = $false; WorkRoot = $WorkRoot; Action = 'FAILED'; Quarantined = $quarantined; Message = $made.Message } }
    $action = if ($quarantined) { 'QUARANTINED' } else { 'CREATED' }
    $msg = if ($quarantined) { "Runner worktree had unexpected changes; moved unchanged to $quarantined and recreated $WorkRoot from origin/$BaseBranch." } else { "Created runner worktree $WorkRoot from origin/$BaseBranch." }
    if ($fetch.ExitCode -ne 0) { $msg += ' (git fetch failed; used the last fetched origin state.)' }
    return [pscustomobject]@{ Ok = $true; WorkRoot = $WorkRoot; Action = $action; Quarantined = $quarantined; Message = $msg }
}

function New-RunnerWorktree {
    param([string]$ControlRoot, [string]$Path, [string]$BaseRef, [bool]$HasBase)
    if (-not $HasBase) { return [pscustomobject]@{ Ok = $false; Message = "$BaseRef does not exist (no baseline fetched yet)." } }
    New-Item -ItemType Directory -Force -Path (Split-Path $Path -Parent) | Out-Null
    $add = Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('worktree', 'add', '--quiet', '--detach', $Path, $BaseRef) -AllowFailure
    if ($add.ExitCode -ne 0) { return [pscustomobject]@{ Ok = $false; Message = "git worktree add failed: $($add.Text)" } }
    return [pscustomobject]@{ Ok = $true; Message = '' }
}

# Extracts origin/<base>:autonomous into .autonomous-dev/logs/runner-bin/<tree> (Git-ignored runtime folder) so the
# runner always runs the merged code, independent of what the user's tree has checked out (T-034). The local
# config.local.psd1 is copied next to it. Keeps the three newest copies.
function Install-RunnerCode {
    param([Parameter(Mandatory)][string]$ControlRoot, [string]$BaseBranch = 'main')
    Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('fetch', '--quiet', 'origin', $BaseBranch) -AllowFailure | Out-Null
    $ref = "refs/remotes/origin/${BaseBranch}"
    $tree = Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('rev-parse', "${ref}:autonomous") -AllowFailure
    if ($tree.ExitCode -ne 0 -or -not $tree.Text) { return [pscustomobject]@{ Ok = $false; Message = "origin/$BaseBranch has no autonomous/ folder." } }
    $binRoot = Join-Path $ControlRoot '.autonomous-dev/logs/runner-bin'
    $dir = Join-Path $binRoot $tree.Text
    $script = Join-Path $dir 'autonomous/autonomous-dev.ps1'
    if (-not (Test-Path -LiteralPath $script)) {
        New-Item -ItemType Directory -Force -Path $binRoot | Out-Null
        $zip = Join-Path $binRoot ("$($tree.Text).zip")
        $tmp = "$dir.tmp-$PID"
        $arch = Invoke-GitText -ProjectRoot $ControlRoot -GitArgs @('archive', '--format=zip', '-o', $zip, $ref, 'autonomous') -AllowFailure
        if ($arch.ExitCode -ne 0) { return [pscustomobject]@{ Ok = $false; Message = "git archive failed: $($arch.Text)" } }
        try {
            Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
            if (-not (Test-Path -LiteralPath $dir)) { Move-Item -LiteralPath $tmp -Destination $dir }
        } finally {
            Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    $local = Join-Path $ControlRoot 'autonomous/config.local.psd1'
    if (Test-Path -LiteralPath $local) { Copy-Item -LiteralPath $local -Destination (Join-Path $dir 'autonomous/config.local.psd1') -Force }
    Get-ChildItem -LiteralPath $binRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne (Get-Item -LiteralPath $dir).FullName } |
        Sort-Object LastWriteTime -Descending | Select-Object -Skip 2 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    (Get-Item -LiteralPath $dir).LastWriteTime = Get-Date
    return [pscustomobject]@{ Ok = $true; ScriptPath = $script; Tree = $tree.Text; Message = '' }
}

# Installs npm dependencies in the runner worktree when node_modules is missing or package-lock.json changed.
# Failures are reported, not fatal (the Claude run can still retry npm ci itself).
function Initialize-RunnerDependencies {
    param([Parameter(Mandatory)][string]$WorkRoot)
    $lock = Join-Path $WorkRoot 'package-lock.json'
    if (-not (Test-Path -LiteralPath $lock)) { return [pscustomobject]@{ Ok = $true; Action = 'NONE'; Message = '' } }
    $hash = (Get-FileHash -LiteralPath $lock -Algorithm SHA256).Hash
    $stamp = Join-Path $WorkRoot 'node_modules/.mu-package-lock.sha256'
    if ((Test-Path -LiteralPath $stamp) -and ((Get-Content -Raw -LiteralPath $stamp).Trim() -eq $hash)) { return [pscustomobject]@{ Ok = $true; Action = 'UP_TO_DATE'; Message = '' } }
    $npm = Get-Command npm -ErrorAction SilentlyContinue
    if ($null -eq $npm) { return [pscustomobject]@{ Ok = $false; Action = 'FAILED'; Message = 'npm is not on PATH.' } }
    Push-Location $WorkRoot
    try { $out = & $npm.Source ci --no-audit --no-fund 2>&1; $code = $LASTEXITCODE } finally { Pop-Location }
    if ($code -ne 0) { return [pscustomobject]@{ Ok = $false; Action = 'FAILED'; Message = "npm ci failed (exit=$code): $((@($out) | Select-Object -Last 3) -join ' ')" } }
    Set-Content -LiteralPath $stamp -Value $hash -Encoding ascii
    return [pscustomobject]@{ Ok = $true; Action = 'INSTALLED'; Message = 'npm ci completed.' }
}

function Invoke-PrepareTaskBranch {
    param(
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string]$TaskId,
        [Parameter(Mandatory)][string]$Slug,
        [Parameter(Mandatory)][hashtable]$Config,
        [switch]$SkipGitHub
    )
    $messages = [System.Collections.Generic.List[string]]::new()
    $prefix = [string]$Config.GitHubBranchPrefix
    $base = [string]$Config.GitHubBaseBranch
    $result = [ordered]@{ Result = ''; Branch = ''; PreviousBranch = ''; CarriedRecords = @(); CarriedChanges = @(); CarriedCommits = @(); MergedCarried = @(); Superseded = ''; MainProtection = 'NOT_CHECKED'; MainCi = 'NOT_CHECKED'; Messages = $messages }
    function Stop-Prepare([string]$Code, [string]$Message) { $result.Result = $Code; $messages.Add($Message); return [pscustomobject]$result }

    if ($TaskId -notmatch '^T-\d{3}[A-Z]?$') { return Stop-Prepare 'STOP_INVALID_ARGUMENT' "TaskId '$TaskId' must look like T-000 or T-000A." }
    if ($Slug -notmatch '^[a-z0-9][a-z0-9-]{1,40}$') { return Stop-Prepare 'STOP_INVALID_ARGUMENT' "Slug '$Slug' must be lowercase letters, digits and hyphens." }

    $classification = Get-WorktreeClassification -ProjectRoot $ProjectRoot
    if ($classification.State -eq 'USER_CHANGES') {
        return Stop-Prepare 'STOP_USER_CHANGES' "User changes present; nothing was switched, staged, stashed or discarded: $($classification.UserChanges -join ', ')"
    }
    $result.CarriedRecords = @($classification.AutonomousRecords)
    $result.CarriedChanges = @($classification.AutonomousChanges)

    $current = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('branch', '--show-current')).Text
    $result.PreviousBranch = $current
    $target = "$prefix/$TaskId-$Slug"

    if (-not $SkipGitHub) {
        $fetch = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('fetch', '--quiet', 'origin') -AllowFailure
        if ($fetch.ExitCode -ne 0) { return Stop-Prepare 'STOP_FETCH_FAILED' 'git fetch origin failed; remote URL and output suppressed.' }
    }
    $originBase = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--verify', '--quiet', "refs/remotes/origin/$base") -AllowFailure
    if ($originBase.ExitCode -ne 0) { return Stop-Prepare 'STOP_NO_BASELINE' "origin/$base does not exist. The initial baseline must be pushed to $base by the user." }

    # Resume an existing branch for this task instead of creating a second one.
    $taskPattern = "$prefix/$TaskId-*"
    $localMatches = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('for-each-ref', '--format=%(refname:short)', "refs/heads/$taskPattern")).Text -split "`n" | Where-Object { $_ })
    $remoteMatches = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('for-each-ref', '--format=%(refname:short)', "refs/remotes/origin/$taskPattern")).Text -split "`n" | Where-Object { $_ } | ForEach-Object { $_ -replace '^origin/', '' })
    $candidates = @(@($localMatches) + @($remoteMatches) | Select-Object -Unique)
    # Branches whose PR is already merged are retired: never resumed, modified or deleted.
    $retired = @{}
    if (-not $SkipGitHub) {
        foreach ($c in $candidates) { $m = Get-MergedPullRequestHead -Branch $c; if ($m) { $retired[$c] = $m } }
    }
    foreach ($c in @($candidates)) {
        if ($retired.ContainsKey($c)) { continue }
        $by = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('config', '--get', "branch.$c.muSupersededBy") -AllowFailure
        if ($by.ExitCode -eq 0 -and $by.Text) { $retired[$c] = [pscustomobject]@{ Number = 0; HeadOid = ''; SupersededBy = $by.Text } }
    }
    if ($retired.Count -gt 0) {
        $messages.Add("Retired (PR already merged or branch superseded, not resumed): $(@($retired.Keys | ForEach-Object { "$_ (#$($retired[$_].Number))" }) -join ', ').")
        $candidates = @($candidates | Where-Object { -not $retired.ContainsKey($_) })
    }
    # A branch whose every existing ref (local and origin) is strictly behind origin/main has no commit of its own:
    # resuming it would start work on old code (T-011-BLOCK-001). It is stale: not resumed, modified or deleted.
    # A branch exactly at origin/main (just created, nothing committed yet) is still resumed.
    $baseSha = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', "refs/remotes/origin/$base")).Text
    $stale = @()
    foreach ($c in $candidates) {
        $shas = @()
        foreach ($ref in @("refs/heads/$c", "refs/remotes/origin/$c")) {
            $v = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--verify', '--quiet', $ref) -AllowFailure
            if ($v.ExitCode -eq 0) { $shas += $v.Text }
        }
        if ($shas.Count -eq 0) { continue }
        $behind = $true
        foreach ($sha in $shas) {
            $anc = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('merge-base', '--is-ancestor', $sha, $baseSha) -AllowFailure
            if ($anc.ExitCode -ne 0 -or $sha -eq $baseSha) { $behind = $false }
        }
        if ($behind) { $stale += $c }
    }
    if ($stale.Count -gt 0) {
        $messages.Add("Stale (behind origin/$base with no commits of its own, not resumed): $($stale -join ', ').")
        $candidates = @($candidates | Where-Object { $stale -notcontains $_ })
    }
    # Commits on a retired current branch that are not in main nor in the merged PR head are carried to the new branch.
    $carryCommits = @()
    if ($retired.ContainsKey($current)) {
        $revArgs = @('rev-list', '--reverse', '--no-merges', $current, "^refs/remotes/origin/$base")
        $headOid = $retired[$current].HeadOid
        if ($headOid -and (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('cat-file', '-e', "$headOid^{commit}") -AllowFailure).ExitCode -eq 0) { $revArgs += "^$headOid" }
        $pending = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs $revArgs).Text -split "`n" | Where-Object { $_ })
        $inBase = @((Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('cherry', "refs/remotes/origin/$base", $current)).Text -split "`n" | Where-Object { $_ -match '^- ' } | ForEach-Object { $_.Substring(2).Trim() })
        $carryCommits = @($pending | Where-Object { $inBase -notcontains $_ })
    }
    if ($candidates.Count -gt 1) { return Stop-Prepare 'STOP_AMBIGUOUS_TASK_BRANCH' "More than one branch exists for ${TaskId}: $($candidates -join ', '). Nothing was changed." }

    if ($candidates.Count -eq 1) {
        $existing = $candidates[0]
        # The newest of the local/remote refs carries all commits; diverged refs are not guessed.
        $hasLocal = $localMatches -contains $existing
        $hasRemote = $remoteMatches -contains $existing
        $tipRef = if ($hasLocal) { "refs/heads/$existing" } else { "refs/remotes/origin/$existing" }
        if ($hasLocal -and $hasRemote) {
            $l = "refs/heads/$existing"; $r = "refs/remotes/origin/$existing"
            $lInR = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('merge-base', '--is-ancestor', $l, $r) -AllowFailure).ExitCode -eq 0
            $rInL = (Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('merge-base', '--is-ancestor', $r, $l) -AllowFailure).ExitCode -eq 0
            if ($lInR -and -not $rInL) { $tipRef = $r }
            elseif (-not $lInR -and -not $rInL) { return Stop-Prepare 'STOP_BRANCH_DIVERGED' "Local and origin $existing have different commits; nothing was changed. Inspect them manually." }
        }
        $based = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('merge-base', '--is-ancestor', "refs/remotes/origin/$base", $tipRef) -AllowFailure
        # A branch checked out in another worktree (e.g. the user's tree) cannot be switched to here; rebuilding
        # it as -N is the same safe path as for a branch main moved past (T-034).
        $elsewhere = $hasLocal -and $current -ne $existing -and (Test-BranchCheckedOutElsewhere -ProjectRoot $ProjectRoot -Branch $existing)
        if ($based.ExitCode -ne 0 -or $elsewhere) {
            # origin/main moved past this branch: it can no longer be published (publish-pr.ps1 requires the current
            # base) and must not be merged or force-pushed. Rebuild it as a new numbered branch (T-030).
            $replay = Invoke-ReplayOntoBase -ProjectRoot $ProjectRoot -SourceRef $tipRef -BaseRef "refs/remotes/origin/$base"
            if (-not $replay.Ok) { return Stop-Prepare 'STOP_REBUILD_CONFLICT' "$existing is behind origin/$base and could not be rebuilt on it: $($replay.Reason) Nothing was changed." }
            $stem = $existing -replace '-\d+$', ''
            $taken = @(@($localMatches) + @($remoteMatches))
            $name = "$stem-2"
            for ($n = 3; $taken -contains $name; $n++) { $name = "$stem-$n" }
            Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('branch', '--no-track', $name, $replay.Sha) | Out-Null
            $sw = Invoke-SwitchCarryingOwned -ProjectRoot $ProjectRoot -SwitchArgs @('switch', $name) -TargetRef "refs/heads/$name" -OwnedPaths (@($result.CarriedRecords) + @($result.CarriedChanges))
            if ($sw.ExitCode -ne 0) {
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('branch', '-D', $name) -AllowFailure | Out-Null   # the ref created just above, never switched to
                return Stop-Prepare 'STOP_SWITCH_FAILED' "Rebuilt $existing as $name but could not switch to it; working tree left unchanged and $name removed. $($sw.Text)"
            }
            Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('config', "branch.$existing.muSupersededBy", $name) | Out-Null
            Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('config', "branch.$name.muSupersedes", $existing) | Out-Null
            $result.Branch = $name
            $result.Result = 'CREATED'
            $result.MergedCarried = @($sw.Merged)
            $result.Superseded = $existing
            $messages.Add("Rebuilt $existing (behind origin/$base) as ${name}: replayed $($replay.Count) commit(s) onto origin/$base. $existing is kept unchanged and is not resumed again; publish-pr.ps1 closes its open PR as superseded.")
        } else {
            $result.Branch = $existing
            if ($current -ne $existing) {
                $switchArgs = if ($localMatches -contains $existing) { @('switch', $existing) } else { @('switch', '--track', '-c', $existing, "origin/$existing") }
                $switch = Invoke-SwitchCarryingOwned -ProjectRoot $ProjectRoot -SwitchArgs $switchArgs -TargetRef $tipRef -OwnedPaths (@($result.CarriedRecords) + @($result.CarriedChanges))
                if ($switch.ExitCode -ne 0) { return Stop-Prepare 'STOP_SWITCH_FAILED' "git switch to $existing was refused; working tree left unchanged. $($switch.Text)" }
                $result.MergedCarried = @($switch.Merged)
            }
            $result.Result = 'RESUMED'
            $messages.Add("Resumed existing task branch $existing (previous branch: $current).")
        }
    } else {
        # Fast-forward local main when possible; never rewrite it.
        $localBase = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('rev-parse', '--verify', '--quiet', "refs/heads/$base") -AllowFailure
        if ($localBase.ExitCode -eq 0 -and $current -ne $base -and (Test-BranchCheckedOutElsewhere -ProjectRoot $ProjectRoot -Branch $base)) {
            # Another worktree owns local main (git refuses to update it from here). Leave it alone: the new
            # branch is based on origin/main anyway, and that worktree fast-forwards it itself (T-028).
            $messages.Add("Local $base is checked out in another worktree; not updated here (the new branch is based on origin/$base).")
        } elseif ($localBase.ExitCode -eq 0) {
            $ff = if ($current -eq $base) {
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('pull', '--ff-only', '--quiet', 'origin', $base) -AllowFailure
            } else {
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('fetch', '--quiet', '.', "refs/remotes/origin/${base}:refs/heads/$base") -AllowFailure
            }
            if ($ff.ExitCode -ne 0) { return Stop-Prepare 'STOP_BASE_DIVERGED' "Local $base cannot be fast-forwarded to origin/$base. Inspect it manually; nothing was rewritten." }
        }
        # A retired branch may already use the plain name; pick the first free numbered name.
        $taken = @(@($localMatches) + @($remoteMatches))
        $name = $target
        for ($n = 2; $taken -contains $name; $n++) { $name = "$target-$n" }
        $create = Invoke-SwitchCarryingOwned -ProjectRoot $ProjectRoot -SwitchArgs @('switch', '--no-track', '-c', $name, "origin/$base") -TargetRef "refs/remotes/origin/$base" -OwnedPaths (@($result.CarriedRecords) + @($result.CarriedChanges))
        if ($create.ExitCode -ne 0) { return Stop-Prepare 'STOP_SWITCH_FAILED' "Could not create $name from origin/$base; working tree left unchanged. $($create.Text)" }
        $result.MergedCarried = @($create.Merged)
        if ($create.Merged.Count -gt 0) { $messages.Add("Merged carried files with origin/${base}: $($create.Merged -join ', ') ($($create.Text)).") }
        foreach ($sha in $carryCommits) {
            $pick = Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('cherry-pick', '--allow-empty', $sha) -AllowFailure
            if ($pick.ExitCode -ne 0) {
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('cherry-pick', '--abort') -AllowFailure | Out-Null
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('switch', $current) -AllowFailure | Out-Null
                Invoke-GitText -ProjectRoot $ProjectRoot -GitArgs @('branch', '-D', $name) -AllowFailure | Out-Null
                return Stop-Prepare 'STOP_CARRY_CONFLICT' "Unmerged commits on retired branch $current could not be replayed onto origin/$base (conflict at $sha). Returned to $current; nothing was rewritten or deleted."
            }
        }
        $result.Branch = $name
        $result.Result = 'CREATED'
        $result.CarriedCommits = @($carryCommits)
        $messages.Add("Created $name from origin/$base (previous branch: $current, left untouched).")
        if ($carryCommits.Count -gt 0) { $messages.Add("Replayed $($carryCommits.Count) unmerged commit(s) from retired branch $current.") }
    }

    if (-not $SkipGitHub) {
        $protection = Get-MainProtectionStatus -BaseBranch $base -RequiredCheck ([string]$Config.GitHubRequiredCheck)
        $result.MainProtection = $protection.Result
        foreach ($line in Format-MainProtectionReport $protection) { if ($line -notlike 'MAIN_PROTECTION=*') { $messages.Add($line) } }
        if ($protection.Result -ne 'VERIFIED') { $messages.Add('Main protection is not verified: push/PR are allowed, but merge-approved-pr.ps1 will refuse to merge.') }
        $result.MainCi = Get-MainCiStatus -BaseBranch $base
    }
    return [pscustomobject]$result
}
