<!--
Project: RIASEC職業興味診断サイト
Version: 0.5.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# ドキュメントガイド

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.5.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 1. 正本
`docs/`配下を要件・設計情報の正本とする。チャット履歴やコードコメントは正本の代替ではない。実装と設計書に差異がある場合、勝手にどちらかへ寄せず、差異を記録して判断する。

## 2. 推奨参照順序
1. `01_requirements.md`
2. `11_adr.md`
3. `02_architecture.md`
4. `03_basic_design.md`
5. `04_detail_design.md`
6. `05_api_design.md` / `06_db_design.md`
7. `07_diagnosis_logic_design.md`
8. `14_question_bank.md`
9. `08_character_design.md`
10. `13_share_card_design.md`
11. `15_rights_research.md`
12. `09_risk_management.md`
13. `10_test_plan.md`
14. `12_implementation_plan.md`
15. `16_autonomous_development.md`
16. `17_result_content.md`
17. `18_redesign_plan.md`（2026-12-09承認の全面改善仕様。UI・質問形式・結果構成・共有カードの正本）
18. `19_development_environment_setup.md`（開発環境の再構築手順。将来のPC移行用）
19. `20_azure_static_web_apps_deployment.md`（Azure Static Web Apps構築・初回デプロイ手順）
20. `21_deployment_operations.md`（デプロイ運用・復旧手順）
21. `WORKFLOW.md`

## 3. 文書責務
要件は「何を/なぜ」、アーキテクチャは「システム全体をどう構成」、基本設計は「利用者から見える画面」、詳細設計は「モジュール内部」、API/DBは外部・永続データ契約、診断ロジックは質問・採点、ADRは判断履歴、実装計画は作業順序を管理する。

## 4. 未確定事項
`U-001`形式で一意に採番し、内容・影響範囲・推奨案・判断者・状態を記録する。解決した場合も行を削除せず、決定内容・日付・関連ADRを追記する。

## 5. レビュー・記録
レビュー結果は`review/`、作業記録・調査・素材来歴・テスト結果は`records/`、ひな形は`templates/`へ保存する。


## 2026-12-07時点のユーザー決定（正本: 01_requirements.md）
- サービス名: RIASEC診断。
- M&U: 将来設立予定の法人名。サービス名ではない。
- 診断: 36問、各RIASECタイプ6問、5段階回答。
- 採点: タイプ別平均点を0〜100点へ変換。
- 診断コード: 丸め前スコアの上位2タイプ。タイはR→I→A→S→E→Cの固定順で処理し、同点表示を付ける。
- 質問: HollandのRIASECを枠組みとした独自質問。質問ごとの個別意図・文献記録は行わず、理論根拠・参考文献は文書単位で管理。
- 技術: Next.js + React + TypeScript + CSS Modules、Static Export。
- 公開: Azure Static Web Apps Free。
- 解析: Application Insights。Cookieなし・固定イベント方式。回答・スコア・2文字コードは送信しない。
- 途中回答: sessionStorageに同一タブ内の再読み込み復元用として一時保存し、完了・再診断時に削除。
- 結果カード: カード型、1080×1350px。
- 対象: 18歳以上がメイン、中高生も対象。
- キャラクター: 提示画像を暫定基準とし、6体を個別管理。
- 権利確認: MVP公開の必須ゲート。

## 6. 日中自律開発
`docs/16_autonomous_development.md`が自律実行の運用正本です。ランタイム状態はリポジトリルートの`.autonomous-dev/`、PowerShellランナーとTask Scheduler登録スクリプトは`autonomous/`、Claude Code向け自律ルールは`.claude/rules/autonomous-development.md`で管理します。
- 自律開発の実行設計: `16_autonomous_development.md`
- Claude Codeの固定ルール: `../CLAUDE.md` と `../.claude/rules/autonomous-development.md`
- タスク/進捗/ブロッカー/判断/日次報告: リポジトリルートの`.autonomous-dev/`
- PowerShell 7ランナー・Task Scheduler操作・緊急停止: `../autonomous/`
- 初回起動はGitHubへの初期ベースラインcommit/pushとclean worktreeを手動で準備し、`setup-check.ps1`合格後に行う。
