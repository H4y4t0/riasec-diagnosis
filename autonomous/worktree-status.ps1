[CmdletBinding()]
param()
# Classifies uncommitted changes for the autonomous workflow (read-only).
#   WORKTREE=CLEAN                    exit 0
#   WORKTREE=AUTONOMOUS_RECORDS_ONLY  exit 0  (records left by an earlier autonomous run; may be carried into the task branch)
#   WORKTREE=AUTONOMOUS_CHANGES       exit 0  (code/doc/asset changes left uncommitted by an earlier autonomous run, unchanged since; carried into the task branch)
#   WORKTREE=USER_CHANGES             exit 2  (stop: never stage/commit/stash/discard user changes)
# Runtime files (RUN_STATE, RUN_COUNTER, logs, lock, STOP, config.local.psd1) are Git-ignored and never block.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

$c = Get-WorktreeClassification -ProjectRoot $projectRoot
Write-Output "WORKTREE=$($c.State)"
foreach ($p in $c.AutonomousRecords) { Write-Output "AUTONOMOUS_RECORD=$p" }
foreach ($p in $c.AutonomousChanges) { Write-Output "AUTONOMOUS_CHANGE=$p" }
foreach ($p in $c.UserChanges) { Write-Output "USER_CHANGE=$p" }
foreach ($p in $c.Runtime) { Write-Output "RUNTIME_TRACKED_WARNING=$p (runtime file appears in git status; it should be untracked and ignored)" }
if ($c.State -eq 'USER_CHANGES') { exit 2 }
exit 0
