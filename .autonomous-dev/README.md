# 自律開発状態管理

このフォルダーが日中自律開発の可変状態の正本。毎朝ここを確認する。

| ファイル | 用途 |
|---|---|
| `PROGRESS.md` | 現在位置・完了フェーズ・次の作業 |
| `TASKS.md` | 優先順位・依存関係・完了条件を持つ作業キュー |
| `BLOCKERS.md` | 人手作業・法務・権利・外部依存 |
| `DECISIONS.md` | 自律判断の記録 |
| `DAILY_REPORT.md` | run単位の実績・テスト・コミット |
| `reviews/` | 自律レビューの記録 |

### ランタイムファイル（Git管理外・ランナーが自動更新・clean判定の対象外）

| ファイル | 用途 |
|---|---|
| `RUN_STATE.md` | 現在のランナー状態 |
| `RUN_COUNTER.json` | 当日のrun回数 |
| `RUNNING.lock` | 二重起動防止ロック（実行中のみ） |
| `STOP` | 停止要求 |
| `RUNNER_EVENTS.md` | ランナー事象（CLI/認証/上限/停止/利用者変更検出）。`status.ps1`で表示 |
| `WORKTREE_OWNERSHIP.json` | 自律runが残した未コミット変更（作業記録・コード等）のハッシュ（`docs/16` §15.3） |
| `logs/` | Claude CLIログ（`logs/README.md`のみ管理） |

ランナーは上記ランタイムファイルだけを書き、上表の作業記録は書かない。PC固有設定は`autonomous/config.local.psd1`（Git管理外）。

`.autonomous-dev/STOP`が存在する場合は停止要求。通常はGit管理外とする。通常停止は`autonomous/stop.ps1`、即時中断が必要な場合のみ`autonomous/emergency-stop.ps1`を使用する。


## GitHub連携

- `autonomous/*`へのpushとmainへのPR mergeはユーザー許可済み。
- pushは`autonomous/publish-pr.ps1`、mergeは`autonomous/merge-approved-pr.ps1`だけを使用する。
- 初回main baseline push、GitHub CLI認証、main branch protectionの設定は利用者が行う。
- `autonomous/*`へのpushとPR経由main squash mergeを許可する。mergeはrequired `quality` checkがpassした場合だけ。`main`直接push、force push、直接git merge、`--admin`、remote branch deletionは禁止。
