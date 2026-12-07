[CmdletBinding()]
param()
# Read-only verification of the GitHub protection for the base branch (main).
# Uses only GET requests. Fails closed: permission or API errors are UNVERIFIABLE, never success.
#   MAIN_PROTECTION=VERIFIED        exit 0
#   MAIN_PROTECTION=INCOMPLETE      exit 2  (missing: PR required / required check / force-push block)
#   MAIN_PROTECTION=NOT_CONFIGURED  exit 2
#   MAIN_PROTECTION=UNVERIFIABLE    exit 3  (cannot read; merge stays blocked)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/AutonomousCommon.ps1')
$config = Get-AutonomousConfig -AutonomousDir $PSScriptRoot
Set-Location (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Write-Output 'MAIN_PROTECTION=UNVERIFIABLE'; Write-Output 'ERROR=GitHub CLI (gh) is not installed.'; exit 3 }
& gh auth status --hostname github.com *> $null
if ($LASTEXITCODE -ne 0) { Write-Output 'MAIN_PROTECTION=UNVERIFIABLE'; Write-Output 'ERROR=GitHub CLI is not authenticated.'; exit 3 }

$status = Get-MainProtectionStatus -BaseBranch ([string]$config.GitHubBaseBranch) -RequiredCheck ([string]$config.GitHubRequiredCheck)
Format-MainProtectionReport $status | Write-Output
switch ($status.Result) {
    'VERIFIED' { exit 0 }
    'UNVERIFIABLE' { exit 3 }
    default { exit 2 }
}
