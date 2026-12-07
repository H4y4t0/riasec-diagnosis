[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$stateDir = Join-Path $projectRoot '.autonomous-dev'
$stopPath = Join-Path $stateDir 'STOP'
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$taskName = [string]$config.ScheduledTaskName
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
Set-Content -Path $stopPath -Value "Emergency stop requested $(Get-Date -Format o)." -Encoding utf8
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($null -ne $task -and $task.State -eq 'Running') {
    Stop-ScheduledTask -TaskName $taskName -ErrorAction Continue
    Write-Warning 'The running scheduled task was interrupted. A file write or current CLI task may have been cut off; inspect git status and the latest log before resuming.'
} else {
    Write-Host 'No running scheduled task was found. STOP switch is set; no new task will start.'
}
