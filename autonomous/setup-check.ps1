[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = $null
$failures = [System.Collections.Generic.List[string]]::new()
$warnings = [System.Collections.Generic.List[string]]::new()

Write-Host '=== M&U Autonomous Development Setup Check ==='
Write-Host "Project: $projectRoot"
Write-Host "PowerShell: $($PSVersionTable.PSVersion)"
if ($PSVersionTable.PSVersion.Major -lt 7) { $failures.Add('PowerShell 7 or later (pwsh) is required.') }
try {
    $config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
    Write-Host "Config: window $($config.StartAt)-$($config.EndAt), MaxRunsPerDay=$($config.MaxRunsPerDay), local overrides: $(if (@($config.LocalOverrides).Count) { $config.LocalOverrides -join ', ' } else { 'none' })"
} catch {
    $failures.Add("Config is invalid: $($_.Exception.Message)")
}

$claude = Get-Command claude -ErrorAction SilentlyContinue
if ($null -eq $claude) {
    $failures.Add('Claude Code CLI is not on PATH.')
} else {
    $versionText = (& claude --version 2>&1 | Out-String).Trim()
    Write-Host "Claude CLI: $versionText"
    $versionMatch = [regex]::Match($versionText, '(?<version>\d+\.\d+\.\d+)')
    if (-not $versionMatch.Success) {
        $failures.Add('Could not parse Claude Code CLI version. Run claude update and verify claude --version.')
    } else {
        $installedVersion = [version]$versionMatch.Groups['version'].Value
        $minimumVersion = [version]'2.1.268'
        if ($installedVersion -lt $minimumVersion) {
            $failures.Add("Claude Code CLI $installedVersion is older than required $minimumVersion. Run: claude update")
        }
    }
    if ([string]::IsNullOrWhiteSpace($env:ANTHROPIC_API_KEY)) {
        $authText = (& claude auth status 2>&1 | Out-String)
        $authExit = $LASTEXITCODE
        if ($authExit -ne 0) {
            $failures.Add('Claude authentication is not ready. Run claude auth login in a terminal.')
        } else {
            try {
                $auth = $authText | ConvertFrom-Json
                if ([string]$auth.authMethod -notin @('claude.ai','oauth_token')) {
                    $failures.Add('Claude Code is not authenticated through Claude subscription OAuth. Use claude auth logout, then claude auth login and select the Claude.ai subscription account.')
                } else {
                    Write-Host 'Claude authentication: subscription OAuth confirmed (account details suppressed)'
                }
            } catch {
                $failures.Add('Could not verify the Claude OAuth authentication method. Re-run claude auth login and retry setup-check.')
            }
        }
    } else {
        $failures.Add('ANTHROPIC_API_KEY is present. Remove it from the environment if you intend to use Pro OAuth; the value was not read or displayed.')
    }
}

$git = Get-Command git -ErrorAction SilentlyContinue
if ($null -eq $git) {
    $failures.Add('Git is not on PATH.')
} else {
    $inside = & git -C $projectRoot rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -eq 0 -and $inside -eq 'true') {
        $branch = (& git -C $projectRoot branch --show-current 2>$null).Trim()
        Write-Host "Git repository: yes (branch=$branch)"
        $trackedRuntime = @(& git -C $projectRoot ls-files -- (Get-AutonomousRuntimePaths) '.autonomous-dev/logs/*.txt' 2>$null | Where-Object { $_ })
        if ($trackedRuntime.Count -gt 0) { $failures.Add("Runtime files are tracked by Git and would dirty the worktree: $($trackedRuntime -join ', '). Merge the v0.6.2 runtime-state fix (git rm --cached) before starting the runner.") }
        $worktree = Get-WorktreeClassification -ProjectRoot $projectRoot
        switch ($worktree.State) {
            'USER_CHANGES' { $failures.Add("Git worktree has user changes: $($worktree.UserChanges -join ', '). Commit or revert them yourself; the runner never stages, commits, stashes or discards them. Runtime files and config.local.psd1 are Git-ignored and do not count.") }
            'AUTONOMOUS_RECORDS_ONLY' { Write-Host "Git worktree: only uncommitted autonomous records ($($worktree.AutonomousRecords -join ', ')); the next task carries them." }
            default { Write-Host 'Git worktree: clean (runtime files are Git-ignored)' }
        }
    } else {
        $failures.Add('This folder is not a Git repository. Create/clone the GitHub repository, place this project in it, commit and push the initial baseline manually, then run setup-check again.')
    }
}


# GitHub push/PR/merge automation requires GitHub CLI and an authenticated account.
$gh = Get-Command gh -ErrorAction SilentlyContinue
if ($null -eq $gh) {
    $failures.Add('GitHub CLI (gh) is not installed. Install gh before enabling automated push/PR/merge.')
} else {
    & gh auth status --hostname github.com *> $null
    if ($LASTEXITCODE -ne 0) {
        $failures.Add('GitHub CLI is not authenticated. Run gh auth login manually; never print or export the token.')
    } else {
        Write-Host 'GitHub CLI authentication: available (credentials suppressed)'
        $repoText = & gh repo view --json defaultBranchRef 2>$null | Out-String
        $repoExit = $LASTEXITCODE
        if ($repoExit -ne 0) {
            $failures.Add('GitHub repository could not be resolved from this folder. Clone/configure the GitHub origin and confirm write access.')
        } else {
            try {
                $repoInfo = $repoText | ConvertFrom-Json
                if ([string]$repoInfo.defaultBranchRef.name -ne 'main') {
                    $failures.Add("GitHub repository default branch is not 'main'. Current default branch: $($repoInfo.defaultBranchRef.name)")
                } else {
                    Write-Host 'GitHub repository: resolved; default branch is main'
                    if ($null -ne $config) {
                        $protection = Get-MainProtectionStatus -BaseBranch ([string]$config.GitHubBaseBranch) -RequiredCheck ([string]$config.GitHubRequiredCheck)
                        foreach ($line in Format-MainProtectionReport $protection) { Write-Host "  $line" }
                        if ($protection.Result -ne 'VERIFIED') {
                            $warnings.Add("Main protection is $($protection.Result). Branch creation/push/PR can run, but merge-approved-pr.ps1 refuses every merge until PR required + required check '$($config.GitHubRequiredCheck)' + force-push block are verified. See docs/16 section 14.5 for the GitHub UI steps.")
                        }
                    }
                }
            } catch {
                $failures.Add('Could not parse GitHub repository metadata. Run gh repo view manually and verify the default branch is main.')
            }
        }
    }
}

$timezone = (Get-TimeZone).Id
Write-Host "Windows time zone: $timezone"
$windowText = if ($null -ne $config) { "$($config.StartAt)-$($config.EndAt)" } else { 'unknown (config invalid)' }
if ($timezone -ne 'Tokyo Standard Time') { $warnings.Add("The configured $windowText window follows Windows local time. Confirm this is the intended local time zone.") }
Write-Host "Window: $windowText local time, every day (shared default in autonomous/config.psd1; per-PC overrides in autonomous/config.local.psd1)."

if ($warnings.Count -gt 0) {
    Write-Host '--- Warnings ---' -ForegroundColor Yellow
    foreach ($w in $warnings) { Write-Host "- $w" -ForegroundColor Yellow }
}
if ($failures.Count -gt 0) {
    Write-Host '--- Required actions ---' -ForegroundColor Red
    foreach ($f in $failures) { Write-Host "- $f" -ForegroundColor Red }
    exit 1
}
Write-Host 'Setup check passed. Before autonomous main merges, configure main protection: PR required + required status check quality + force push disabled + branch deletion disabled + admins cannot bypass.' -ForegroundColor Green
Write-Host 'GitHub plan note: protected branches are available on Free for public repositories; private repositories require Pro/Team/Enterprise. No visibility or plan change is made automatically.' -ForegroundColor Yellow
exit 0
