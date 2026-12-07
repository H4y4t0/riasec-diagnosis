[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$stopPath = Join-Path $projectRoot '.autonomous-dev/STOP'
New-Item -ItemType File -Path $stopPath -Force | Out-Null
Set-Content -Path $stopPath -Value "Stop requested $(Get-Date -Format o). Current bounded task may finish; no new task will start." -Encoding utf8
Write-Host 'STOP switch created. The runner will stop after the current bounded Claude task and will not start another task.'
Write-Host 'For an emergency immediate interruption, press Ctrl+C in the runner console or end the task from Task Scheduler (this may interrupt in-progress file edits).'
