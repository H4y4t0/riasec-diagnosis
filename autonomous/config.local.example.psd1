@{
    # Copy this file to autonomous/config.local.psd1 (Git-ignored) to override
    # autonomous/config.psd1 on this PC only. Only the keys below may be overridden;
    # any other key (for example GitHub safety settings) is rejected by the runner.
    #
    # Example: initial 2-run smoke test across the whole day.
    # StartAt = '00:00'
    # EndAt = '23:59'
    # MaxRunsPerDay = 2
    #
    # Other overridable keys:
    # ScheduleIntervalMinutes, MaxTurnsPerRun, Model, RetryDelayMinutes,
    # MaxConsecutiveErrors, RecheckMinutes, LogRetentionDays
}
