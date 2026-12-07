<!-- Project: RIASEC診断 / Version: 0.6.2-draft / Updated: 2026-12-08 -->
# 開発・設計変更ワークフロー

## 1. 正本と作業状態
- 仕様の正本: `docs/`
- Claude Codeの恒久ルール: `CLAUDE.md` / `.claude/rules/`
- 自律開発の可変状態: `.autonomous-dev/`
- 実行・スケジューラー設計: `docs/16_autonomous_development.md`
- Git履歴は変更追跡の正本。チャット履歴を仕様の正本にしない。

## 2. 自律タスク開始
1. `CLAUDE.md`、`docs/README.md`、対象設計書、関連ADRを読む。
2. `pwsh -NoProfile -File autonomous/worktree-status.ps1`で変更を分類し、現在ブランチ、直近の`git log`を確認する。`USER_CHANGES`は保護して停止する。ランタイムファイル（RUN_STATE等）と`config.local.psd1`はGit管理外で判定対象外。
3. `.autonomous-dev/PROGRESS.md`、`TASKS.md`、`BLOCKERS.md`、`DECISIONS.md`を読む。
4. 優先度・依存・ブロッカーを確認し、実行可能な最小タスクを1つ選ぶ。
5. 目的、対象範囲、完了条件、テストを作業記録に明記する。
6. `pwsh -NoProfile -File autonomous/prepare-task-branch.ps1 -TaskId <ID> -Slug <slug>`でタスクブランチへ移る（既存なら再開）。現在ブランチが別の`autonomous/*`でも停止理由にしない。

## 3. 自律判断
- 承認済み要件の範囲での設計・実装・テスト・レビュー判断はClaude Codeが行い、逐一ユーザー承認を待たない。
- 推奨案を新たな確定仕様に変えない。既承認仕様にない大きな製品判断が必要な場合はADR/Blockerに記録し、独立タスクを続ける。
- 料金発生、Azureリソース作成、公開・デプロイ、DNS、第三者契約、法的判断、権利許諾、秘密情報の操作、回答データの収集範囲拡大は人手判断とする。
- 権利未確認は公開ブロッカーであり、ローカル開発全体を止める理由ではない。

## 4. 仕様変更
1. 変更要求と理由を明文化する。
2. 影響する要件・設計書・テスト・素材を洗い出す。
3. 重要な技術判断はADRへ記録する。
4. 関連文書を同じ作業単位で更新する。
5. 変更差分を横断レビューする。
6. 未解決点をBLOCKERSへ追加し、依存しないタスクへ進む。

## 5. 実装・テスト
- 既承認仕様のみを実装する。
- 変更に対応する単体・結合・E2Eテストを追加・実行する。
- lint/typecheck/test/buildを実施し、実行できなかったテストは未実施と記録する。
- `out/`成果物サイズ、回答データの外部送信、Application Insightsイベント、Cookie/SDKストレージを検証する。
- UIはモバイル、キーボード、フォーカス、コントラスト、代替テキストを確認する。

## 6. コミット
- 1コミットは論理的にまとまった変更とする。
- `git diff --check`、テスト、差分レビュー、`git status`を確認する。
- 自律開発用ブランチへのローカルコミットは許可する。
- ユーザー許可により、`autonomous/*`へのGitHub pushとPR経由の`main` squash mergeを許可する。pushは`autonomous/publish-pr.ps1`、mergeは`autonomous/merge-approved-pr.ps1`だけを使う。
- `main`への直接push、force push、直接`git merge`、`gh pr merge --admin`、remote branch deletionは禁止する。Azure公開・課金変更も引き続き禁止する。
- GitHub Actionsのrequired `quality` checkがpassし、PRが`main`宛て・`autonomous/*`発・非Draft・MERGEABLEであることを確認してからmergeする。
- ユーザーの未コミット変更を上書きしない。
- ランタイムファイル（`.autonomous-dev/RUN_STATE.md`等、`autonomous/config.local.psd1`）をstage/commitしない。`git add -A`ではなくパスを明示してstageする。

## 7. 自律ランナーの状態
Claude Codeは各タスク終了時、`.autonomous-dev/`を更新して次のいずれかを出力する。
- `AUTONOMOUS_STATUS: DONE`
- `AUTONOMOUS_STATUS: WAIT_UNTIL=<ISO-8601 timestamp>`
- `AUTONOMOUS_STATUS: STOP_BLOCKED`
- `AUTONOMOUS_STATUS: STOP_NO_TASKS`

STOPファイル、稼働時間、再試行、ログ、Task Schedulerの扱いは`docs/16_autonomous_development.md`に従う。

## 8. 作業終了時の引き継ぎ
`DAILY_REPORT.md`に日付、run番号、作業ID、変更ファイル、テスト結果、レビュー結果、コミットID、ブロッカー、次の作業を記録する。`PROGRESS.md`と`TASKS.md`も同期する。


## 7. GitHub PR・merge運用
- ユーザー許可により、`autonomous/*`へのpushとPR経由のmain mergeは自律実行できる。
- pushは`autonomous/publish-pr.ps1`だけで行う。GitHub CLI認証とclean worktreeが必須。
- mergeは`autonomous/merge-approved-pr.ps1`だけで行う。required `quality` checkのpass、PR base=`main`、head=`autonomous/*`、非Draft、MERGEABLE、head SHAの不変を確認する。
- squash mergeのみ。`--admin`、force push、main直接push、remote branch deleteはしない。
- GitHub branch protectionがレビュー等を要求しmergeを拒否した場合は回避せずBLOCKERSに残す。
- merge確認後にローカルmainを`git pull --ff-only origin main`で更新し、次タスク用ブランチをmainから作成する。
