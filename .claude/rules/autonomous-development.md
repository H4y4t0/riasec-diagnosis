# 自律開発ルール

- `docs/16_autonomous_development.md`と`CLAUDE.md`に従う。
- `.autonomous-dev/TASKS.md`の優先順位と依存関係を守り、1セッションで原則1タスクだけ完了させる。
- ユーザーが承認済みの範囲における技術・設計・テスト上の判断は自分で行い、理由をDECISIONSまたはADRに残す。
- 質問・回答・得点・2文字診断コードは外部送信しない。アクセス解析は承認済み固定イベントだけ。
- 不明確な点を勝手に仕様化しない。重大判断が必要ならBlockerにして他の作業を続ける。
- 権利確認が終わっていない素材・質問を公開しない。ローカルプレビュー/テストは許可。
- GitHubへのpushとmainへのマージはユーザーから許可済み。ただし`autonomous/*`ブランチのpushと、`main`をbaseにしたPR経由のsquash mergeに限定し、`autonomous/publish-pr.ps1`・`autonomous/merge-approved-pr.ps1`だけを使う。mainへの直接push、force push、直接git merge、`gh pr merge --admin`、ブランチ削除は禁止。
- Secrets、`.env*`、鍵ファイル、OAuthトークンの読み取り・表示・記録・コミット・送信は禁止。
- PR merge前に必須`quality`チェックが存在し、すべてpassであること、PRがmain宛て・非Draft・MERGEABLEであること、確認したhead SHAが変わっていないことを確認する。Checksが未設定・pending・fail・skippingの場合はマージしない。`--admin`等で保護を回避しない。
- push/merge操作がClaude CodeのAuto Modeまたはdenyルールでブロックされたら、回避・別コマンドへの偽装をせずBLOCKERSに理由を記録する。
- タスク完了時にPROGRESS/TASKS/DAILY_REPORT/必要なDECISIONS/BLOCKERSを更新し、テスト結果とコミットIDを残す。
- 最終行は必ず`AUTONOMOUS_STATUS: DONE`、`AUTONOMOUS_STATUS: WAIT_UNTIL=<ISO-8601>`、`AUTONOMOUS_STATUS: STOP_BLOCKED`、`AUTONOMOUS_STATUS: STOP_NO_TASKS`のいずれかとする。

- ランタイムファイル（RUN_STATE/RUN_COUNTER/RUNNING.lock/STOP/RUNNER_EVENTS/WORKTREE_OWNERSHIP/logs）と`autonomous/config.local.psd1`はGit管理外であり、clean判定に含めずcommitもしない。変更確認は`autonomous/worktree-status.ps1`、ブランチ遷移は`autonomous/prepare-task-branch.ps1`、保護ルール確認は`autonomous/check-main-protection.ps1`を使う（docs/16 §15、ADR-011）。
- `.claude/settings.json`ではBashとPowerShellの両方で直接push/mergeコマンドをdenyし、ガードスクリプト2本だけをallowする。PowerShellツールは`CLAUDE_CODE_USE_POWERSHELL_TOOL=1`で有効化する。
- GitHubのmain branch protection / rulesetが利用できない場合（例: GitHub Freeのprivate repository）は、required checkが検出できずmerge scriptが停止する。公開化・プラン変更はClaude Codeが判断しない。
