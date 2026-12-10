[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$TaskId,
    [Parameter(Mandatory = $true)][string]$Slug
)
# Guarded transition to `autonomous/<TaskId>-<Slug>` from any branch (including autonomous/bootstrap-ci).
# - Stops (exit 2) when user changes exist; never stages, commits, stashes, discards or deletes anything.
# - Resumes an existing local/remote branch for the same task instead of creating a duplicate,
#   unless its PR is already merged (retired): then a new branch is created (numbered name if needed) and
#   unmerged local commits of a retired current branch are replayed onto it. A branch strictly behind origin/main
#   with no commits of its own is stale and is not resumed either (T-028).
# - Does not update local main when another worktree has it checked out (T-028).
# - When origin/main moved past the resumable task branch, rebuilds it as <branch>-N: its own commits are replayed
#   onto origin/main in a temporary worktree (record conflicts only when both sides purely added lines). The old
#   branch is kept, marked superseded and never resumed; publish-pr.ps1 closes its open PR (T-030).
# - Autonomous-owned uncommitted files that also changed on the target are merged 3-way (MERGED_CARRIED);
#   a conflict stops with nothing changed.
# - Otherwise fast-forwards local main (if present) and creates the branch from origin/main without upstream tracking.
# - Reports main protection and the latest main CI run. Unverified protection does not block branch creation,
#   but merge-approved-pr.ps1 will refuse to merge.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
Set-Location $projectRoot

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Write-Output 'PREPARE=STOP_GH_MISSING'; exit 2 }
& gh auth status --hostname github.com *> $null
if ($LASTEXITCODE -ne 0) { Write-Output 'PREPARE=STOP_GH_AUTH'; exit 2 }

$r = Invoke-PrepareTaskBranch -ProjectRoot $projectRoot -TaskId $TaskId -Slug $Slug -Config $config
Write-Output "PREPARE=$($r.Result)"
Write-Output "BRANCH=$($r.Branch)"
Write-Output "PREVIOUS_BRANCH=$($r.PreviousBranch)"
Write-Output "MAIN_PROTECTION=$($r.MainProtection)"
Write-Output "MAIN_CI=$($r.MainCi)"
foreach ($p in $r.CarriedRecords) { Write-Output "CARRIED_RECORD=$p" }
foreach ($p in $r.CarriedChanges) { Write-Output "CARRIED_CHANGE=$p" }
foreach ($c in $r.CarriedCommits) { Write-Output "CARRIED_COMMIT=$c" }
foreach ($m in $r.MergedCarried) { Write-Output "MERGED_CARRIED=$m" }
if ($r.Superseded) { Write-Output "SUPERSEDES=$($r.Superseded)" }
foreach ($m in $r.Messages) { Write-Output "NOTE=$m" }
if ($r.Result -in @('CREATED', 'RESUMED')) { exit 0 }
exit 2
