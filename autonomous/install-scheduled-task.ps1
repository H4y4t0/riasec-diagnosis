[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$taskName = [string]$config.ScheduledTaskName
$pwsh = (Get-Command pwsh.exe -ErrorAction Stop).Source
$runner = Join-Path $PSScriptRoot 'autonomous-dev.ps1'
$start = [DateTime]::ParseExact([string]$config.StartAt, 'HH:mm', [Globalization.CultureInfo]::InvariantCulture)
$end = [DateTime]::ParseExact([string]$config.EndAt, 'HH:mm', [Globalization.CultureInfo]::InvariantCulture)

$actionArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$runner`" -ProjectRoot `"$projectRoot`""
$action = New-ScheduledTaskAction -Execute $pwsh -Argument $actionArgs -WorkingDirectory $projectRoot

# Explicit triggers avoid relying on mutable Repetition properties of a daily trigger.
$triggers = @()
for ($at = $start; $at -lt $end; $at = $at.AddMinutes([int]$config.ScheduleIntervalMinutes)) {
    $triggers += New-ScheduledTaskTrigger -Daily -At $at
}
$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$triggers += New-ScheduledTaskTrigger -AtLogOn -User $identity
$principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -WakeToRun -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 24)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $triggers -Principal $principal -Settings $settings -Description 'M&U RIASEC diagnosis daytime autonomous development runner.' -Force | Out-Null
Write-Host "Registered scheduled task: $taskName"
Write-Host "Window: $($config.StartAt)-$($config.EndAt); triggers every $($config.ScheduleIntervalMinutes) minutes + logon."
Write-Host 'The task runs with the current interactive user; keep Windows signed in and network available.'
Write-Host 'Run .\autonomous\start.ps1 to remove STOP (if present) and start now.'
