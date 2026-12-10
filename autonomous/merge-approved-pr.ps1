[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 2147483647)]
    [int]$PullRequestNumber,

    [ValidateRange(0, 120)]
    [int]$WaitForChecksMinutes = 15
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$baseBranch = [string]$config.GitHubBaseBranch
$branchPrefix = [string]$config.GitHubBranchPrefix
$requiredCheckName = [string]$config.GitHubRequiredCheck
$checkIntervalSeconds = [int]$config.GitHubCheckIntervalSeconds

function Invoke-Git([string[]]$GitArgs) {
    $output = & git @GitArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "git $($GitArgs -join ' ') failed (exit=$code). Output: $(($output | Out-String).Trim())" }
    return (($output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
}
function Invoke-GhJson([string[]]$GhArgs) {
    $output = & gh @GhArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "gh $($GhArgs -join ' ') failed (exit=$code). Output: $(($output | Out-String).Trim())" }
    # stderr hint lines (ErrorRecord) must not be mixed into the JSON on success.
    $text = (($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
    return ($text | ConvertFrom-Json)
}
function Get-Pr {
    return Invoke-GhJson @('pr','view',[string]$PullRequestNumber,'--json','baseRefName,headRefName,state,isDraft,mergeable,headRefOid,mergedAt,url,mergeCommit')
}
function Get-RequiredChecks {
    # gh pr checks returns exit code 8 while checks are pending. Its JSON is still
    # useful in that case, so accept 0 and 8 and fail closed for every other code.
    $output = & gh pr checks ([string]$PullRequestNumber) --required --json name,bucket 2>&1
    $code = $LASTEXITCODE
    $text = (($output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
    if ($code -notin @(0, 8)) {
        throw "gh pr checks failed (exit=$code). Output: $text"
    }
    $text = (($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    try { return @($text | ConvertFrom-Json) }
    catch { throw 'Could not parse required check status JSON; merge refused.' }
}

Set-Location $projectRoot
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub CLI (gh) is not installed.' }
& gh auth status --hostname github.com *> $null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not authenticated. Run gh auth login manually.' }

$status = Invoke-Git @('status','--porcelain','--untracked-files=all')
if (-not [string]::IsNullOrWhiteSpace($status)) { throw 'Merge denied: local working tree must be clean.' }

# GitHub-side protection must be verified (PR required, required check, force push blocked).
# Permission/API errors are UNVERIFIABLE and stop the merge (fail closed).
$protection = Assert-MainProtectionForMerge -BaseBranch $baseBranch -RequiredCheck $requiredCheckName
foreach ($w in @($protection.Warnings)) { Write-Warning $w }

$pr = Get-Pr
if ([string]$pr.baseRefName -ne $baseBranch) { throw "Merge denied: PR base must be '$baseBranch'." }
if ([string]$pr.headRefName -notmatch ('^' + [regex]::Escape($branchPrefix) + '/')) { throw "Merge denied: PR head must be under '$branchPrefix/'." }
if ([string]$pr.state -ne 'OPEN') { throw "Merge denied: PR state is not OPEN (state=$($pr.state))." }
if ([bool]$pr.isDraft) { throw 'Merge denied: pull request is still a draft.' }
if ([string]$pr.mergeable -ne 'MERGEABLE') { throw "Merge denied: GitHub reports mergeable='$($pr.mergeable)'. Resolve conflicts or wait for GitHub's calculation." }
$headSha = [string]$pr.headRefOid
if ($headSha -notmatch '^[0-9a-fA-F]{40}$') { throw 'Merge denied: could not verify the PR head commit SHA.' }

$deadline = (Get-Date).AddMinutes($WaitForChecksMinutes)
$checks = @()
while ($true) {
    $checks = @(Get-RequiredChecks)
    if ($checks.Count -eq 0) { throw "Merge denied: no required status checks are configured for '$baseBranch'. Configure the 'quality' check as required in GitHub branch protection." }
    $quality = @($checks | Where-Object { [string]$_.name -eq $requiredCheckName })
    if ($quality.Count -eq 0) { throw "Merge denied: required check '$requiredCheckName' is missing." }
    $bad = @($checks | Where-Object { [string]$_.bucket -in @('fail','cancel','skipping') })
    if ($bad.Count -gt 0) { throw "Merge denied: one or more required checks did not pass: $(($bad | ForEach-Object { "$($_.name)=$($_.bucket)" }) -join ', ')" }
    $pending = @($checks | Where-Object { [string]$_.bucket -ne 'pass' })
    if ($pending.Count -eq 0) { break }
    if ((Get-Date) -ge $deadline) { throw "Required checks are still pending after $WaitForChecksMinutes minutes. PR remains open; do not bypass checks." }
    Start-Sleep -Seconds $checkIntervalSeconds
}

# Re-fetch metadata immediately before merge; refuse if the source changed during CI checks.
$latest = Get-Pr
if ([string]$latest.headRefOid -ne $headSha) { throw 'Merge denied: PR head changed while checks were running. Re-run checks on the new commit.' }
if ([string]$latest.state -ne 'OPEN' -or [string]$latest.mergeable -ne 'MERGEABLE') { throw 'Merge denied: PR state or mergeability changed before merge.' }

# Only squash merge. Deliberately omit --admin, --auto, --delete-branch, and any force operation.
$mergeOutput = & gh pr merge $PullRequestNumber --squash --match-head-commit $headSha 2>&1
$mergeCode = $LASTEXITCODE
if ($mergeCode -ne 0) {
    throw "GitHub rejected the merge (exit=$mergeCode). No admin bypass was attempted. Output: $(($mergeOutput | Out-String).Trim())"
}

# gh reports merged PRs as state=MERGED. Allow a short delay for GitHub to publish the merged state.
$after = Get-Pr
for ($attempt = 1; $attempt -le 5 -and -not (Test-PullRequestMerged $after); $attempt++) {
    Start-Sleep -Seconds 3
    $after = Get-Pr
}
if (-not (Test-PullRequestMerged $after)) {
    throw "GitHub CLI returned success but the PR is not confirmed merged (state=$($after.state)). Inspect the PR before retrying."
}

# Move the local checkout to the merged main using fast-forward only.
# If main is already checked out in another worktree (e.g. the runner's), git refuses to switch here:
# the merge itself is confirmed, so report it and leave this worktree detached at the merged commit.
$currentBranch = Invoke-Git @('branch','--show-current')
$baseInOtherWorktree = ($currentBranch -ne $baseBranch) -and (Test-BranchCheckedOutElsewhere -ProjectRoot $projectRoot -Branch $baseBranch)
if ($baseInOtherWorktree) {
    Invoke-Git @('fetch','--quiet','origin',$baseBranch) | Out-Null
    Invoke-Git @('switch','--detach',('origin/' + $baseBranch)) | Out-Null
    Write-Output "MERGED_PR_NUMBER=$PullRequestNumber"
    Write-Output "MERGED_PR_URL=$($after.url)"
    Write-Output "MERGE_COMMIT=$($after.mergeCommit.oid)"
    Write-Output "LOCAL_BRANCH=DETACHED ($baseBranch is checked out in another worktree; it fast-forwards there on the next prepare-task-branch)"
    exit 0
}
if ($currentBranch -ne $baseBranch) {
    $localMain = Invoke-Git @('branch','--list',$baseBranch)
    if ([string]::IsNullOrWhiteSpace($localMain)) {
        Invoke-Git @('switch','--track','-c',$baseBranch,('origin/' + $baseBranch)) | Out-Null
    } else {
        Invoke-Git @('switch',$baseBranch) | Out-Null
    }
}
Invoke-Git @('pull','--ff-only','origin',$baseBranch) | Out-Null
$finalStatus = Invoke-Git @('status','--porcelain','--untracked-files=all')
if (-not [string]::IsNullOrWhiteSpace($finalStatus)) { throw 'PR was merged, but local main is not clean after fast-forward. Inspect local state before continuing.' }

Write-Output "MERGED_PR_NUMBER=$PullRequestNumber"
Write-Output "MERGED_PR_URL=$($after.url)"
Write-Output "MERGE_COMMIT=$($after.mergeCommit.oid)"
Write-Output "LOCAL_BRANCH=$baseBranch"
