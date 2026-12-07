[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$stopPath = Join-Path $projectRoot '.autonomous-dev/STOP'
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$taskName = [string]$config.ScheduledTaskName
if (Test-Path $stopPath) { Remove-Item -Path $stopPath -Force }
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($null -eq $task) { throw "Scheduled task '$taskName' is not installed. Run .\autonomous\install-scheduled-task.ps1 first." }
Start-ScheduledTask -TaskName $taskName
Write-Host "Started $taskName. STOP switch removed."
