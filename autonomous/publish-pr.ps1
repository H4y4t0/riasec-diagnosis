[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateLength(8, 120)]
    [string]$Title,

    [Parameter(Mandatory = $true)]
    [ValidateLength(20, 20000)]
    [string]$Body
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
$baseBranch = [string]$config.GitHubBaseBranch
$branchPrefix = [string]$config.GitHubBranchPrefix

function Invoke-Git([string[]]$GitArgs) {
    $output = & git @GitArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "git $($GitArgs -join ' ') failed (exit=$code). Output: $(($output | Out-String).Trim())" }
    return (($output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
}
function Invoke-Gh([string[]]$GhArgs) {
    $output = & gh @GhArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "gh $($GhArgs -join ' ') failed (exit=$code). Output: $(($output | Out-String).Trim())" }
    return (($output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine).Trim()
}

Set-Location $projectRoot
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git is not installed.' }
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub CLI (gh) is not installed.' }

# Authentication check: never print auth output or tokens.
& gh auth status --hostname github.com *> $null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not authenticated. Run gh auth login manually.' }

$branch = Invoke-Git @('branch','--show-current')
if ($branch -notmatch ('^' + [regex]::Escape($branchPrefix) + '/[A-Za-z0-9._/-]+$')) {
    throw "Push denied: current branch '$branch' is not under '$branchPrefix/'. Direct pushes to main or other branches are not permitted."
}

$status = Invoke-Git @('status','--porcelain','--untracked-files=all')
if (-not [string]::IsNullOrWhiteSpace($status)) { throw 'Push denied: working tree must be clean after the task commit.' }

$repoInfo = (Invoke-Gh @('repo','view','--json','defaultBranchRef')) | ConvertFrom-Json
if ([string]$repoInfo.defaultBranchRef.name -ne $baseBranch) {
    throw "Repository default branch must be '$baseBranch'. No push was attempted."
}

# Confirm origin is a GitHub remote without printing the URL (it could contain embedded credentials).
$remoteUrl = Invoke-Git @('remote','get-url','origin')
if ($remoteUrl -notmatch '(?i)(github\.com[:/])') { throw 'origin is not a github.com remote. No push was attempted.' }
if ($remoteUrl -match '://[^/]*@') { throw 'origin URL contains embedded user information. Remove it and use gh authentication; URL was not printed.' }

Invoke-Git @('fetch','--quiet','origin',$baseBranch) | Out-Null
$ancestor = & git merge-base --is-ancestor "origin/$baseBranch" 'HEAD' 2>$null
if ($LASTEXITCODE -ne 0) { throw "Branch '$branch' is not based on the current origin/$baseBranch. Rebase safely before publishing; no force push is allowed." }

$ahead = [int](Invoke-Git @('rev-list','--count',"origin/$baseBranch..HEAD"))
if ($ahead -lt 1) { throw 'There are no commits ahead of the base branch.' }

$changedFiles = @((Invoke-Git @('diff','--name-only',"origin/$baseBranch...HEAD")) -split "`r?`n" | Where-Object { $_ })
$forbiddenPath = '(?i)(^|/)(\.env($|\.)|\.claude/settings\.local\.json$|\.autonomous-dev/logs/|secrets?(/|$)|credentials?(/|$))|(^|/)(id_rsa|id_ed25519|known_hosts)(\.|$)|\.(pem|key|p12|pfx|jks|kdbx|sqlite|sqlite3|db|dump|tfstate)$'
$unsafeFiles = @($changedFiles | Where-Object { $_ -match $forbiddenPath })
if ($unsafeFiles.Count -gt 0) {
    throw "Push denied because the commit contains protected local/secret paths: $($unsafeFiles -join ', ')"
}
# Runtime files (RUN_STATE, RUN_COUNTER, lock, STOP, runner events, ownership manifest, config.local) must never be
# published. Deleting (untracking) a legacy runtime file is allowed.
$runtimeFiles = @(Get-PublishBlockedRuntimeFiles -ProjectRoot $projectRoot -BaseRef "origin/$baseBranch")
if ($runtimeFiles.Count -gt 0) {
    throw "Push denied because the commit adds or changes runtime files that must stay local and Git-ignored: $($runtimeFiles -join ', ')"
}

# Normal fast-forward update only. This command never pushes main and never force-pushes.
Invoke-Git @('push','--set-upstream','origin',$branch) | Out-Null

$existingJson = Invoke-Gh @('pr','list','--state','open','--head',$branch,'--base',$baseBranch,'--json','number,url','--limit','1')
$existing = @($existingJson | ConvertFrom-Json)
if ($existing.Count -gt 0) {
    foreach ($n in @(Close-SupersededPullRequest -Branch $branch -BaseBranch $baseBranch -NewNumber ([int]$existing[0].number))) { Write-Output "SUPERSEDED_PULL_REQUEST_CLOSED=$n" }
    Write-Output "PULL_REQUEST_NUMBER=$($existing[0].number)"
    Write-Output "PULL_REQUEST_URL=$($existing[0].url)"
    Write-Output 'PULL_REQUEST_ACTION=UPDATED_EXISTING'
    exit 0
}

$created = Invoke-Gh @('pr','create','--base',$baseBranch,'--head',$branch,'--title',$Title,'--body',$Body,'--no-maintainer-edit')
$urlMatch = [regex]::Match($created, 'https://github\.com/[^\s]+/pull/(\d+)')
if (-not $urlMatch.Success) { throw 'PR creation returned no recognizable GitHub pull request URL. The branch push may have succeeded; inspect gh pr list.' }
foreach ($n in @(Close-SupersededPullRequest -Branch $branch -BaseBranch $baseBranch -NewNumber ([int]$urlMatch.Groups[1].Value))) { Write-Output "SUPERSEDED_PULL_REQUEST_CLOSED=$n" }
Write-Output "PULL_REQUEST_NUMBER=$($urlMatch.Groups[1].Value)"
Write-Output "PULL_REQUEST_URL=$($urlMatch.Value)"
Write-Output 'PULL_REQUEST_ACTION=CREATED'
