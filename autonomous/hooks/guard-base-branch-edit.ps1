[CmdletBinding()]
param()
# Claude Code PreToolUse hook for Edit/Write/MultiEdit/NotebookEdit (T-014, T-009-BLOCK-001 recurrence prevention).
# Refuses edits to files of a Git worktree whose current branch is the base branch (main), so that task work
# always happens on an autonomous/<TASK-ID>-<slug> branch prepared by prepare-task-branch.ps1.
# Allowed on main: .autonomous-dev/ records (a run that cannot prepare a branch must still record the blocker).
# Exit 0 = allow, exit 2 = block (stderr is shown to Claude). Fails open on unexpected input so that a broken
# hook never blocks unrelated work; the runner's hash-based ownership (WORKTREE_OWNERSHIP.json) is the backstop.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }
    $payload = $raw | ConvertFrom-Json -AsHashtable
    $toolInput = if ($payload.ContainsKey('tool_input')) { $payload['tool_input'] } else { $null }
    if ($null -eq $toolInput) { exit 0 }
    $target = $null
    foreach ($key in 'file_path', 'notebook_path') {
        if ($toolInput.ContainsKey($key) -and -not [string]::IsNullOrWhiteSpace([string]$toolInput[$key])) { $target = [string]$toolInput[$key]; break }
    }
    if ($null -eq $target) { exit 0 }
    if (-not [IO.Path]::IsPathRooted($target)) {
        $cwd = if ($payload.ContainsKey('cwd') -and $payload['cwd']) { [string]$payload['cwd'] } else { (Get-Location).Path }
        $target = Join-Path $cwd $target
    }
    # Walk up to the nearest existing directory (Write may create new folders).
    $dir = Split-Path -Parent $target
    while ($dir -and -not (Test-Path -LiteralPath $dir -PathType Container)) { $dir = Split-Path -Parent $dir }
    if (-not $dir) { exit 0 }

    $top = (& git -C $dir rev-parse --show-toplevel 2>$null)
    if ($LASTEXITCODE -ne 0 -or -not $top) { exit 0 }   # not inside a Git worktree
    $branch = (& git -C $dir branch --show-current 2>$null)
    if ($LASTEXITCODE -ne 0) { exit 0 }

    $base = 'main'
    $configPath = Join-Path $top 'autonomous/config.psd1'
    if (Test-Path -LiteralPath $configPath) {
        try { $cfg = Import-PowerShellDataFile -LiteralPath $configPath; if ($cfg.GitHubBaseBranch) { $base = [string]$cfg.GitHubBaseBranch } } catch { }
    }
    if ($branch -ne $base) { exit 0 }

    $full = [IO.Path]::GetFullPath($target) -replace '\\', '/'
    $root = ([IO.Path]::GetFullPath($top) -replace '\\', '/').TrimEnd('/')
    $rel = if ($full.StartsWith("$root/", [StringComparison]::OrdinalIgnoreCase)) { $full.Substring($root.Length + 1) } else { $full }
    if ($rel -like '.autonomous-dev/*') { exit 0 }

    [Console]::Error.WriteLine("Blocked: '$rel' is on the base branch '$base'. Run 'pwsh -NoProfile -File autonomous/prepare-task-branch.ps1 -TaskId <TASK-ID> -Slug <slug>' first and edit on the task branch. Only .autonomous-dev/ records may be edited on $base.")
    exit 2
} catch {
    exit 0
}
