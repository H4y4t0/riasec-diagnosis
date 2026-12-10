# Test double for the GitHub CLI, used only by autonomous/tests/run-tests.ps1 (placed first on PATH).
# Behaviour is selected with $env:FAKE_GH_MODE; every call is appended to $env:FAKE_GH_LOG.
# It never contacts GitHub.
$call = $args -join ' '
if ($env:FAKE_GH_LOG) { Add-Content -LiteralPath $env:FAKE_GH_LOG -Value $call -Encoding utf8 }
$mode = [string]$env:FAKE_GH_MODE

$classicVerified = '{"required_pull_request_reviews":{"required_approving_review_count":0},"required_status_checks":{"strict":false,"contexts":["quality"],"checks":[{"context":"quality","app_id":15368}]},"allow_force_pushes":{"enabled":false},"allow_deletions":{"enabled":false},"enforce_admins":{"enabled":true}}'
$classicIncomplete = '{"required_pull_request_reviews":{"required_approving_review_count":0},"required_status_checks":{"strict":false,"contexts":[],"checks":[]},"allow_force_pushes":{"enabled":true},"allow_deletions":{"enabled":false},"enforce_admins":{"enabled":false}}'
$rulesetsVerified = '[{"type":"pull_request","parameters":{"required_approving_review_count":0}},{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"quality"}]}},{"type":"non_fast_forward"},{"type":"deletion"}]'
$notProtected = "{`"message`":`"Branch not protected`",`"status`":`"404`"}`ngh: Branch not protected (HTTP 404)"
$forbidden = "{`"message`":`"Resource not accessible by integration`",`"status`":`"403`"}`ngh: Resource not accessible by integration (HTTP 403)"

if ($call -match '^auth status') { exit 0 }
if ($call -match '^run list') { '[]'; exit 0 }
if ($call -match '^repo view') { '{"defaultBranchRef":{"name":"main"}}'; exit 0 }
# FAKE_GH_OPEN="branch=number;..." lists open PRs by head branch (used for superseded-PR closing).
if ($call -match '^pr list --state open --head (\S+)') {
    $b = $Matches[1]
    foreach ($pair in ([string]$env:FAKE_GH_OPEN -split ';' | Where-Object { $_ })) {
        $k, $v = $pair -split '=', 2
        if ($k -eq $b) { "[{`"number`":$v}]"; exit 0 }
    }
    '[]'; exit 0
}
if ($call -match '^pr close \d+') { exit 0 }
# FAKE_GH_MERGED="branch=headSha;branch2=headSha2" lists branches whose PR is merged.
if ($call -match '^pr list --head (\S+) --state merged') {
    $b = $Matches[1]
    foreach ($pair in ([string]$env:FAKE_GH_MERGED -split ';' | Where-Object { $_ })) {
        $k, $v = $pair -split '=', 2
        if ($k -eq $b) { "[{`"number`":27,`"headRefOid`":`"$v`"}]"; exit 0 }
    }
    '[]'; exit 0
}
if ($call -match '^api .*branches/main/protection$') {
    switch ($mode) {
        'verified' { $classicVerified; exit 0 }
        'incomplete' { $classicIncomplete; exit 0 }
        'ruleserror' { $classicVerified; exit 0 }
        'forbidden' { $forbidden; exit 1 }
        default { $notProtected; exit 1 }   # notprotected, rulesets
    }
}
if ($call -match '^api .*rules/branches/main$') {
    switch ($mode) {
        'rulesets' { $rulesetsVerified; exit 0 }
        'forbidden' { $forbidden; exit 1 }
        'ruleserror' { $forbidden; exit 1 }
        default { '[]'; exit 0 }
    }
}
"fake gh: unexpected call: $call"
exit 1
