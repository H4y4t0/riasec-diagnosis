<!-- Project: RIASEC診断 / Version: 0.5.0-draft / Updated: 2026-12-07 -->
# 日中自律開発ランナー設計レビュー

## 判定
条件付きPASS（設計・スクリプト雛形の作成完了。Windows実機テスト前のため本番運用可能とは判定しない）

## 確認した項目
| 観点 | 結果 | 備考 |
|---|---|---|
| 作業キュー | PASS | T-000〜T-013、依存関係・完了条件を定義 |
| 状態管理 | PASS | PROGRESS/TASKS/BLOCKERS/DECISIONS/DAILY_REPORT/RUN_STATE |
| 実行時間 | PASS | 09:00〜18:00、30分おき・ログオン時 |
| 二重起動 | PASS | ファイル排他ロックとTask Scheduler IgnoreNew |
| 再試行 | PASS | 一般CLIエラー5分後、利用上限/ブロッカーは最大60分間隔で再確認 |
| 停止手段 | PASS | `.autonomous-dev/STOP`による通常停止、`emergency-stop.ps1`による緊急中断 |
| 権限 | PASS | Auto Mode、permission-promptなしで未承認操作はdeny、bypass禁止 |
| Pro課金経路 | PASS | v2.1.268+、Claude.ai OAuth、ANTHROPIC_API_KEY存在時は停止 |
| Git保護 | PASS（v0.5時点） | 当時はpush/merge/deploy禁止。2026-12-07のユーザー許可により、v0.6でfeature push・PR mergeをガード付きで許可。Azure deployは禁止継続 |
| 秘密情報 | PASS | `.env*`等を禁止、認証情報をログに出さないルール |
| 日次実行回数 | PASS | `RUN_COUNTER.json`で永続化、Git管理外 |
| セッション履歴 | PASS | `--no-session-persistence`を指定し、進捗は状態ファイルに記録 |
| 緊急停止 | PASS | STOP要求後にTask Schedulerの実行中タスクを停止する専用スクリプト |
| Windows実機実行 | 未実施 | PowerShell 7/Task Scheduler上での2タスクスモークテストが必要。PowerShell 7がないため実機構文・登録テストは未実施 |

## リスク・制約
- Auto Modeは安全性を高めるが、危険操作を完全に防ぐ保証ではない。分離された作業用リポジトリで使用する。
- `--permission-prompts none`では、Claude Codeが安全側に拒否した操作は自動では突破しない。BLOCKERSに記録する。
- PCの電源断・ログアウト・ネットワーク断・Claude利用上限では実行が止まる/待機する。
- Pro/Max等の利用枠はClaudeアプリとClaude Codeで共有される。連続24時間の稼働保証はない。
- スケジューラー登録・CLI認証・Git初期ベースラインは利用者PCでの初回作業が必要。
- 自動レビューは独立した人間レビューではない。公開・権利・課金は手動承認が必須。

## Windows初回テストの合格条件
1. `setup-check.ps1`が正しい環境でExit 0、未準備環境でExit 1。
2. Task Schedulerに30分トリガーとログオン時トリガーが登録される。
3. 2タスクを連続完了し、DAILY_REPORT/PROGRESS/TASKSが更新される。
4. 同時起動を試みても2つ目のランナーが`ALREADY_RUNNING`で終了する。
5. STOPファイル作成後、新しいタスクが開始されない。
6. 18:00以降はClaudeセッションを開始しない。
7. 利用上限・認証失敗・CLIエラーがBLOCKERS/RUN_STATEへ安全に記録され、秘密値が含まれない。
8. ローカル専用ブランチへのcommitのみで、push・main merge・deployが発生しない。
