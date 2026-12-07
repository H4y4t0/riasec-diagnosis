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
Write-Host "Worktree: $($worktree.State)"
foreach ($p in $worktree.UserChanges) { Write-Host "  user change: $p" }
foreach ($p in $worktree.AutonomousRecords) { Write-Host "  autonomous record (uncommitted): $p" }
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
Get-Content (Join-Path $projectRoot '.autonomous-dev/PROGRESS.md') -ErrorAction SilentlyContinue
Write-Host '--- Active blockers (first 80 lines) ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/BLOCKERS.md') -ErrorAction SilentlyContinue | Select-Object -First 80
