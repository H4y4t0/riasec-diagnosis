[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$config = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
$taskName = [string]$config.ScheduledTaskName
Write-Host '=== M&U Autonomous Development ==='
Write-Host "Project: $projectRoot"
Write-Host "Stop switch: $(Test-Path (Join-Path $projectRoot '.autonomous-dev/STOP'))"
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($null -eq $task) { Write-Host "Scheduled task: NOT INSTALLED" } else {
    $info = Get-ScheduledTaskInfo -TaskName $taskName
    Write-Host "Scheduled task: $($task.State)"
    Write-Host "Last run: $($info.LastRunTime)"
    Write-Host "Last result: $($info.LastTaskResult)"
}
Write-Host '--- RUN_STATE.md ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/RUN_STATE.md') -ErrorAction SilentlyContinue
Write-Host '--- PROGRESS.md ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/PROGRESS.md') -ErrorAction SilentlyContinue
Write-Host '--- Active blockers (first 80 lines) ---'
Get-Content (Join-Path $projectRoot '.autonomous-dev/BLOCKERS.md') -ErrorAction SilentlyContinue | Select-Object -First 80
