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
- `pwsh -NoProfile -File autonomous/tests/run-tests.ps1`: 16 passed / 0 failed（AR-1〜AR-6e、AR-P、AR-R。`docs/10_test_plan.md` §11）
- ミューテーション確認: `.gitignore`から`.autonomous-dev/RUN_STATE.md`を一時削除するとAR-1がFAIL（復元済み）
- `python scripts/validate_project.py`: passed
- PowerShell構文解析（`autonomous/**/*.ps1`）: エラー0
- 未実施（Passとしない）: 実ランナー起動スモーク、実GitHubに対する保護ルール確認、Task Scheduler経由の2回テスト、Linux（CI）上での回帰テスト実行はPRの`quality`結果で確認する
