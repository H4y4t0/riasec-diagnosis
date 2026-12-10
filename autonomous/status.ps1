[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$taskName = [string]$config.ScheduledTaskName
Write-Host '=== M&U Autonomous Development ==='
Write-Host "Project: $projectRoot"
Write-Host "Stop switch: $(Test-Path (Join-Path $projectRoot '.autonomous-dev/STOP'))"
Write-Host "Effective window: $($config.StartAt)-$($config.EndAt); MaxRunsPerDay=$($config.MaxRunsPerDay); local overrides: $(if (@($config.LocalOverrides).Count) { $config.LocalOverrides -join ', ' } else { 'none' })"
$worktree = Get-WorktreeClassification -ProjectRoot $projectRoot
Write-Host "This tree (yours; never blocks the runner): $($worktree.State)"
$workRoot = Get-RunnerWorktreePath -ControlRoot $projectRoot -Config $config
$recordsRoot = $projectRoot
if (Test-Path -LiteralPath (Join-Path $workRoot '.git')) {
    $rw = Get-WorktreeClassification -ProjectRoot $workRoot
    $branch = (& git -C $workRoot branch --show-current 2>$null)
    Write-Host "Runner worktree: $workRoot ($($rw.State); branch: $(if ($branch) { $branch } else { 'detached' }))"
    foreach ($p in $rw.UserChanges) { Write-Host "  unexpected change (quarantined at the next check): $p" }
    foreach ($p in $rw.AutonomousRecords) { Write-Host "  autonomous record (uncommitted): $p" }
    $recordsRoot = $workRoot
} else { Write-Host "Runner worktree: $workRoot (not created yet; the runner creates it from origin/main)" }
foreach ($q in @(Get-QuarantinedRunnerWorktrees -ControlRoot $projectRoot -WorkRoot $workRoot)) { Write-Host "Quarantined runner worktree (review, then keep or git worktree remove): $q" }
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($null -eq $task) { Write-Host "Scheduled task: NOT INSTALLED" } else {
    $info = Get-ScheduledTaskInfo -TaskName $taskName
    Write-Host "Scheduled task: $($task.State)"
    Write-Host "Last run: $($info.LastRunTime)"
    Write-Host "Last result: $($info.LastTaskResult)"
}
Write-Host '--- RUN_STATE.md ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/RUN_STATE.md') -ErrorAction SilentlyContinue
Write-Host '--- RUNNER_EVENTS.md (last 20 lines, local only) ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/RUNNER_EVENTS.md') -ErrorAction SilentlyContinue | Select-Object -Last 20
Write-Host '--- PROGRESS.md ---'
Get-Content (Join-Path $recordsRoot '.autonomous-dev/PROGRESS.md') -ErrorAction SilentlyContinue
Write-Host '--- Active blockers (first 80 lines) ---'
Get-Content (Join-Path $recordsRoot '.autonomous-dev/BLOCKERS.md') -ErrorAction SilentlyContinue | Select-Object -First 80
