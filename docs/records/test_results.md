<!--
Project: RIASEC職業興味診断サイト
Version: 0.3.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# テスト結果記録

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.3.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 初期設計フェーズ
- アプリケーションテスト: 未実施（実装なし）。
- 文書レビュー: `docs/review/initial_self_review.md`参照。
- 未実施テストをPassとして扱わない。
- 実装開始後、テストコマンド、環境、日時、結果、失敗、関連コミットを記録する。


## 2026-12-08 T-000A 自律ランナー回帰テスト
- 環境: Windows 11、PowerShell 7.7.0、Git for Windows
- `pwsh -NoProfile -File autonomous/tests/run-tests.ps1`: 17 passed / 0 failed（AR-1〜AR-7、AR-P、AR-R。`docs/10_test_plan.md` §11）
- ミューテーション確認: `.gitignore`から`.autonomous-dev/RUN_STATE.md`を一時削除するとAR-1がFAIL（復元済み）
- `python scripts/validate_project.py`: passed
- PowerShell構文解析（`autonomous/**/*.ps1`）: エラー0
- 未実施（Passとしない）: 実ランナー起動スモーク、実GitHubに対する保護ルール確認、Task Scheduler経由の2回テスト、Linux（CI）上での回帰テスト実行はPRの`quality`結果で確認する

## 2026-12-08 T-000A CI・統合結果 / T-000B
- PR #1 CI `quality`（push・pull_request）: pass。CIログで「Autonomous runner tests: 17 passed, 0 failed」（ubuntu-latest）を確認。
- 実リポジトリ: `prepare-task-branch.ps1`で`MAIN_PROTECTION=VERIFIED`、`MAIN_CI=SUCCESS`、タスクブランチ作成を確認。
- 不具合検出: `merge-approved-pr.ps1`のmerge後判定（state=CLOSED要求）がgh実出力`MERGED`と不一致 → T-000Bで修正。
- T-000B: `run-tests.ps1` 18 passed / 0 failed（AR-8追加）。

## 2026-12-08 T-008
- `npm run lint`/`typecheck`/`test`(8ファイル40件)/`build`: Pass。`python scripts/validate_project.py`: Pass。
- 未実施（Passとしない）: ブラウザー目視・キーボード・モバイル幅・a11y自動検査（T-011）。

## 2026-12-10 T-011 品質・アクセシビリティ・プライバシー検証
- 環境: Windows 11、Node 22系、Microsoft Edge（`@playwright/test`のchannel=msedge）、`out/`を`e2e/serve-out.mjs`（127.0.0.1:4173）で配信。
- `npm run test:e2e`（Playwright 18件）: **18 passed**。内訳:
  - flow.spec: E2E-001/004/007/010（完走→結果、完了時にsessionStorage削除）、E2E-003（未回答は進めない）、E2E-009（再読み込みで復元）、キーボードで開始・回答・矢印移動、再診断ダイアログ（Escで閉じる・背景へフォーカスが移らない）。
  - quality.spec: axe-core 4.14.1（wcag2a/2aa/21a/21aa/best-practice、color-contrast含む）を `/`・`/diagnosis/`（導入・質問ページ）・結果画面・`/types/`・`/privacy/`・`/terms/` で実行し違反0、360px幅で横スクロールなし（5ページ）、診断完走中の外部オリジン通信0・送信系/本文付きリクエスト0・Cookie0、`/result/`直接アクセスは404。
- `npm test`（Vitest）91件 Pass（`vitest.config.ts`で`e2e/`を除外）、`npm run lint`・`typecheck`・`build` Pass、`npm audit --omit=dev` 脆弱性0、`python scripts/validate_project.py` Pass。
- `out/`容量: 約13.4MB（`du -sk out` = 13763KB。キャラクター透過PNG・OGP含む）。
- 発見: 重大問題なし。Next.jsのリンク先読み（HEAD、同一オリジン、本文なし）のみ検出されるため送信判定から除外。
- 未実施（Passとしない）: Firefox/Safari・実機モバイル、文字拡大200%、スクリーンリーダー実機、カード画像（Canvas）の目視とダウンロード実行、Web Share実機、Application Insights実接続時の通信確認（接続文字列なし。無効時の通信0は上記で確認）、CIへのE2E組み込み（Edge/Chromium導入方針が未決のためローカル実行のみ）、ネットワークタブでのクロスオリジン画像確認。
