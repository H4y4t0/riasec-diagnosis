@{
    # Shared defaults (Git-managed). Per-PC overrides go in autonomous/config.local.psd1
    # (Git-ignored; see config.local.example.psd1). Only an allowlist of keys may be overridden.

    # Local system time; set Windows timezone to Tokyo Standard Time for JST.
    StartAt = '09:00'
    EndAt = '18:00'

    # Task Scheduler will retry at this interval if a previous runner exited.
    ScheduleIntervalMinutes = 30

    # Claude Code CLI bounds.
    MaxTurnsPerRun = 30
    MaxRunsPerDay = 100
    Model = 'sonnet'

    # Retry behavior.
    RetryDelayMinutes = 5
    MaxConsecutiveErrors = 3
    RecheckMinutes = 60

    # Dedicated runner worktree (T-034). Empty = sibling folder "<project folder>-autonomous". Claude runs only there,
    # so changes in the user's tree (editor, next dev, manual edits) never block the runner.
    RunnerWorktree = ''

    # Local logs are kept outside Git.
    LogRetentionDays = 14
    ScheduledTaskName = 'MU-Autonomous-Dev'

    # GitHub automation: feature branches are pushed by a guarded script; main is merged only via a PR.
    GitHubBaseBranch = 'main'
    GitHubBranchPrefix = 'autonomous'
    GitHubRequiredCheck = 'quality'
    GitHubCheckIntervalSeconds = 20
}
