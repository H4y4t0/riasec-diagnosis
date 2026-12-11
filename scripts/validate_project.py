from __future__ import annotations

import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQUIRED_FILES = [
    "CLAUDE.md",
    "docs/01_requirements.md",
    "docs/11_adr.md",
    "docs/14_question_bank.md",
    "docs/15_rights_research.md",
    "docs/16_autonomous_development.md",
    "docs/17_result_content.md",
    ".claude/settings.json",
    "autonomous/config.psd1",
    "autonomous/config.local.example.psd1",
    "autonomous/lib/AutonomousCommon.ps1",
    "autonomous/worktree-status.ps1",
    "autonomous/check-main-protection.ps1",
    "autonomous/prepare-task-branch.ps1",
    "autonomous/tests/run-tests.ps1",
]

def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)

for rel in REQUIRED_FILES:
    if not (ROOT / rel).is_file():
        fail(f"Required file is missing: {rel}")

question_text = (ROOT / "docs/14_question_bank.md").read_text(encoding="utf-8")
ids = re.findall(r"(?m)^\|\s*\d+\s*\|\s*Q-([RIASEC])-([0-9]{2})\s*\|", question_text)
if len(ids) != 36:
    fail(f"Question bank must contain exactly 36 question IDs; found {len(ids)}")
counts = Counter(code for code, _ in ids)
for code in "RIASEC":
    if counts[code] != 6:
        fail(f"Question bank must contain 6 questions for {code}; found {counts[code]}")
if len(set(ids)) != 36:
    fail("Question IDs must be unique")

rows = re.findall(r"(?m)^\|\s*(\d+)\s*\|\s*Q-([RIASEC])-([0-9]{2})\s*\|\s*([RIASEC])\s*\|", question_text)
if [int(r[0]) for r in rows] != list(range(1, 37)):
    fail("Question display order must be 1..36 in sequence")
if any(r[1] != r[3] for r in rows):
    fail("Question ID type letter must match the measured type column")
if any(rows[i][1] == rows[i - 1][1] for i in range(1, len(rows))):
    fail("Consecutive questions must not share the same type (docs/14 section 4)")
logic_text = (ROOT / "docs/07_diagnosis_logic_design.md").read_text(encoding="utf-8")
for formula in ("((sum(answerValues) / 6) - 1) / 4 * 100", "R → I → A → S → E → C"):
    if formula not in logic_text:
        fail(f"docs/07 must state the approved rule: {formula}")
claude_text = (ROOT / "CLAUDE.md").read_text(encoding="utf-8")
for needle in ("((sum / 6) - 1) / 4 * 100", "R→I→A→S→E→C"):
    if needle not in claude_text:
        fail(f"CLAUDE.md must state the approved rule: {needle}")

# Result content (docs/17): all 30 ordered two-type codes, each with the required fields.
content_text = (ROOT / "docs/17_result_content.md").read_text(encoding="utf-8")
content_blocks = re.split(r"(?m)^#### ", content_text)[1:]
content_codes = [b[:2] for b in content_blocks]
expected_codes = {a + b for a in "RIASEC" for b in "RIASEC" if a != b}
if len(content_codes) != 30 or set(content_codes) != expected_codes:
    fail("docs/17 must define exactly the 30 ordered two-type codes (no duplicates, no same-type codes)")
for block in content_blocks:
    for label in ("- 名称:", "- 紹介:", "- 興味の傾向:", "- 活動例:", "- 問い:"):
        if label not in block:
            fail(f"docs/17 code {block[:2]} is missing field {label}")
content_body = "".join(content_blocks)
for banned in ("適職", "天職", "向いています", "能力が高い", "あなたは.{0,12}な人です"):
    if re.search(banned, content_body):
        fail(f"docs/17 must not contain assertive expression: {banned}")

# Type-level result content (docs/17 section 2A, ContentDraft-0.2): exactly 6 type blocks with all fields.
type_blocks = re.split(r"(?m)^##### ", content_text)[1:]
if [b[0] for b in type_blocks] != list("RIASEC"):
    fail("docs/17 section 2A must define the 6 types R/I/A/S/E/C in order")
for block in type_blocks:
    for label in ("- 特徴:", "- 価値観:", "- 強み:", "- ストレス:"):
        if label not in block:
            fail(f"docs/17 type {block[0]} is missing field {label}")
# Combination-level new structure (ContentDraft-0.2): blocks that carry a tagline must carry every new field.
for block in content_blocks:
    if "- ひと言:" in block:
        for label in ("- 組み合わせ:", "- こんなことありませんか:", "- 相性のよい環境:", "- キャリアのヒント:", "- 2位による強み:"):
            if label not in block:
                fail(f"docs/17 code {block[:2]} is missing field {label}")
# Rights gate (docs/15 section 7): a completed LC row must name a reviewer, a date and an evidence location.
rights_text = (ROOT / "docs/15_rights_research.md").read_text(encoding="utf-8")
lc_rows = re.findall(r"(?m)^\|\s*(LC-\d{3})\s*\|(.*)\|\s*$", rights_text)
if len(lc_rows) < 8:
    fail("docs/15 section 7 must list LC-001..LC-008")
for lc_id, rest in lc_rows:
    cells = [c.strip() for c in rest.split("|")]
    if len(cells) < 6:
        continue
    status, reviewer, date, evidence = cells[2], cells[3], cells[4], cells[5]
    if re.search(r"(完了|解決|確認済)", status) and not re.search(r"(未完了|未確認|未解決)", status):
        for label, value in (("reviewer", reviewer), ("date", date), ("evidence", evidence)):
            if not value or "未" in value:
                fail(f"{lc_id} is marked complete but its {label} is not recorded in docs/15 section 7")

settings = json.loads((ROOT / ".claude/settings.json").read_text(encoding="utf-8"))
permissions = settings.get("permissions", {})
allow = permissions.get("allow", [])
deny = permissions.get("deny", [])
required_allow = [
    "Bash(pwsh -NoProfile -File autonomous/publish-pr.ps1 *)",
    "Bash(pwsh -NoProfile -File autonomous/merge-approved-pr.ps1 *)",
    "PowerShell(pwsh -NoProfile -File autonomous/publish-pr.ps1 *)",
    "PowerShell(pwsh -NoProfile -File autonomous/merge-approved-pr.ps1 *)",
]
for rule in required_allow:
    if rule not in allow:
        fail(f"Missing guarded GitHub permission allow rule: {rule}")
required_deny = [
    "Bash(git push *)", "Bash(git merge *)", "Bash(gh pr create *)", "Bash(gh pr merge *)",
    "PowerShell(git push *)", "PowerShell(git merge *)", "PowerShell(gh pr create *)", "PowerShell(gh pr merge *)",
    "Bash(gh api *)", "PowerShell(gh api *)", "PowerShell(az *)",
]
for rule in required_deny:
    if rule not in deny:
        fail(f"Direct GitHub mutation must remain denied: {rule}")
if settings.get("env", {}).get("CLAUDE_CODE_USE_POWERSHELL_TOOL") != "1":
    fail("PowerShell tool must be explicitly enabled because Bash deny rules alone do not restrict PowerShell.")

# Runtime state must stay out of Git (ADR-011): ignored and untracked.
RUNTIME_PATHS = [
    ".autonomous-dev/STOP",
    ".autonomous-dev/RUNNING.lock",
    ".autonomous-dev/RUN_STATE.md",
    ".autonomous-dev/RUN_COUNTER.json",
    ".autonomous-dev/RUNNER_EVENTS.md",
    ".autonomous-dev/WORKTREE_OWNERSHIP.json",
    "autonomous/config.local.psd1",
]
gitignore_lines = {line.strip() for line in (ROOT / ".gitignore").read_text(encoding="utf-8").splitlines()}
for rel in RUNTIME_PATHS:
    if rel not in gitignore_lines:
        fail(f"Runtime file must be listed in .gitignore: {rel}")
if ".autonomous-dev/logs/*" not in gitignore_lines:
    fail("Runner logs must be ignored: .autonomous-dev/logs/*")
try:
    tracked = subprocess.run(
        ["git", "-C", str(ROOT), "ls-files", "--", *RUNTIME_PATHS],
        capture_output=True, text=True, check=True,
    ).stdout.split()
except (OSError, subprocess.CalledProcessError):
    tracked = None  # not a git checkout (e.g. extracted archive); the .gitignore check above still applies
if tracked:
    fail(f"Runtime files must not be tracked by Git: {', '.join(tracked)}")

package_json = ROOT / "package.json"
if package_json.exists():
    package = json.loads(package_json.read_text(encoding="utf-8"))
    scripts = package.get("scripts", {})
    for required in ("lint", "typecheck", "test", "build"):
        if required not in scripts:
            fail(f"package.json must define npm script '{required}' before CI can validate the app")
    if not (ROOT / "package-lock.json").is_file():
        fail("package-lock.json is required when package.json exists")

# Azure Static Web Apps deployment guard (docs/20, ADR-014). The deploy must stay gated:
# main only, after quality, and only when the user sets AZURE_SWA_DEPLOY_ENABLED=true.
swa_config = ROOT / "public" / "staticwebapp.config.json"
if not swa_config.is_file():
    fail("public/staticwebapp.config.json is required (copied to the root of out/ for Azure Static Web Apps)")
else:
    if swa_config.stat().st_size >= 20 * 1024:
        fail("staticwebapp.config.json must stay under the Azure 20 KB limit")
    swa = json.loads(swa_config.read_text(encoding="utf-8"))
    if swa.get("responseOverrides", {}).get("404", {}).get("rewrite") != "/404.html":
        fail("staticwebapp.config.json must rewrite 404 responses to /404.html")
ci = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
deploy_gate = "(github.event_name == 'push' || github.event_name == 'workflow_dispatch') && github.ref == 'refs/heads/main' && vars.AZURE_SWA_DEPLOY_ENABLED == 'true'"
ci_lf = ci.replace(chr(13) + chr(10), chr(10))
deploy_marker = chr(10) + "  deploy:"
deploy_block = ci_lf.split(deploy_marker, 1)[1] if deploy_marker in ci_lf else ""
if not deploy_block:
    fail("ci.yml must define the gated deploy job")
for needle in ("needs: quality", deploy_gate, "secrets.AZURE_STATIC_WEB_APPS_API_TOKEN", "skip_app_build: true", "Azure/static-web-apps-deploy@v1"):
    if needle not in deploy_block:
        fail(f"ci.yml deploy job must contain: {needle}")
if "pull_request_target" in ci:
    fail("ci.yml must not use pull_request_target (secrets must never reach fork pull requests)")
for path in (ROOT / ".github" / "workflows").glob("*.y*ml"):
    if path.name != "ci.yml" and "static-web-apps-deploy" in path.read_text(encoding="utf-8"):
        fail(f"Only ci.yml may deploy to Azure Static Web Apps (duplicate/auto-generated workflow: {path.name})")

print("M&U project validation passed: required docs, 36 questions, 6 types x 6, unique IDs, 30 result codes, Claude permissions, runtime state untracked.")
