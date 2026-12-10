# CLAUDE.md — RIASEC職業興味診断サイト

## 1. 最優先ルール
- `docs/`を要件・設計の正本とする。
- 実装コードは承認済み要件・ADR・設計書に従う。
- 推奨事項・暫定案・未確定事項を確定仕様として扱わない。
- 不足仕様を独断で補わない。安全に進められる範囲だけ実施し、必要な判断をU-IDのブロッカーとして報告する。
- MVP対象外の会員機能、診断回答/結果履歴の保存、求人連携、診断結果分析、DB/業務API、管理画面等を先行実装しない。Application Insightsの固定アクセスイベントは承認済み。
- ユーザーの明示承認なしに公開・デプロイ・外部サービス契約を行わない。

## 2. 作業開始時の必須確認
1. `docs/README.md`
2. `docs/01_requirements.md`
3. `docs/11_adr.md`
4. 対象機能の設計書
5. `docs/WORKFLOW.md`
6. `git status`、`git log -5 --oneline`

## 3. 診断ロジックの確定仕様
- 質問数は36問、R/I/A/S/E/C各6問。
- 回答尺度は1〜5の5段階。
- 各タイプの平均点を0〜100へ変換する。`score = ((sum / 6) - 1) / 4 * 100`。
- 順位は丸め前の得点で決定する。同点はR→I→A→S→E→Cの固定順でタイブレークし、同点表示を付ける。この順序は理論的優位を意味しない。
- 診断コードは上位2タイプの2文字。3位をコードに含めない。
- 独自質問を標準化検査・妥当性検証済み尺度と称さない。
- 「適職が分かる」「能力を測定する」等の断定をしない。
- 6タイプコードはR/I/A/S/E/Cで統一する。
- 診断途中の回答・現在位置はsessionStorageに一時保存する。同一タブの再読み込みで復元し、診断完了・再診断開始時に削除する。サーバー送信は禁止。
- 質問ごとの作成意図・参考文献の個別記録は要求しない。理論的根拠・参考文献は`docs/records/references.md`で一括管理する。
- サービス名は「RIASEC診断」。M&Uは法人設立予定名称であり、サービス名として扱わない。
- 同じ入力は常に同じ結果となる純粋関数として設計する。

## 4. キャラクター
- 既存素材を優先し、形状・頭身・タッチ・配色を勝手に変更しない。
- 6体はオオカミ/フクロウ/ネコ/イヌ/ライオン/リス。
- 2位タイプのための30種類のキャラクター差分は作らない。表現は承認済みのカード仕様に従う。
- 原本画像は上書きしない。

## 5. 設計書更新
仕様・実装・テストに変更がある場合、影響する文書を同じ作業単位で更新する。重要な判断はADRへ記録する。文書とコードの差異を発見したら`docs/records/`へ記録し、勝手に隠さない。

## 6. 品質・セキュリティ
- TypeScriptの型を安易に`any`へ逃がさない。
- 依存関係は必要最小限にする。
- 回答・結果・個人情報をログへ出さない。
- 回答・スコア・2文字コードを外部送信しない。Application Insightsの固定イベントは承認済み。SDK Cookie/SDKストレージは無効化する。診断回答用sessionStorageは承認済みであり、用途を限定する。
- 秘密情報をコード・Gitへ含めない。
- UIはキーボード操作・フォーカス・コントラスト・モバイル対応を確認する。
- 変更に応じてテストを追加・更新する。

## 7. 作業完了報告
作業ID、変更ファイル、設計書更新、テストコマンドと結果、未解決事項、ブロッカー、コミットID、次の作業を報告する。未実施テストをPassと記載しない。


## 8. 質問バンク・権利確認
- 36問の質問正本は`docs/14_question_bank.md`。質問ごとの作成意図・参考文献の個別管理は行わず、参考資料は`docs/records/references.md`に一括管理する。
- 質問文を既存検査から転載・翻訳・言い換えしない。質問文変更時は質問バンク、診断ロジック、テスト、変更履歴を更新する。
- 権利調査の正本は`docs/15_rights_research.md`。LC-001〜LC-008の公開前ゲートを解決するまで本番公開しない。
- ユーザー指定のキャラクター画像を暫定基準とし、造形を変更しない。画像の生成履歴・ライセンスを確認するまで商用利用可と断定しない。


## 9. 日中自律開発（重要）
- 自律運用の正本は`docs/16_autonomous_development.md`。
- 作業キューと状態の正本は`.autonomous-dev/`。毎回PROGRESS/TASKS/BLOCKERS/DECISIONSを確認する。
- 通常の設計・実装・テスト・レビュー判断はClaude Codeに委任されている。毎回ユーザー承認を求めず、承認済み仕様の範囲で合理的に判断して進める。
- 未解決の外部依存や法務・権利確認があっても、ローカル開発可能な独立タスクは継続する。
- 各CLIセッションで扱う作業は原則1タスク。完了時にテスト、設計書更新、DAILY_REPORT、PROGRESS、TASKS、DECISIONSを更新する。
- 成功したタスクは、差分確認・テスト・`git diff --check`後に`autonomous/<TASK-ID>-<slug>`ブランチへコミットする。
- ユーザー許可によりGitHubへのfeature-branch pushと`main`へのPR mergeを自律実行してよい。ただし`autonomous/publish-pr.ps1`で`autonomous/*`だけをpushし、`autonomous/merge-approved-pr.ps1`で`quality`必須チェック通過済みのPRだけをsquash mergeする。直接main push、force push、`--admin`、直接git mergeは禁止。
- 本番デプロイ、Azureリソース変更、課金変更、商標/法的判断、第三者契約は自律実行しない。
- `AUTONOMOUS_STATUS: DONE / WAIT_UNTIL=... / STOP_BLOCKED / STOP_NO_TASKS`のいずれかを最終出力に含める。
- `.autonomous-dev/STOP`が存在するとき、新しい作業を開始しない。
- 権利確認が完了していない質問・キャラクター・ロゴを公開しない。ローカル実装・プレビューは可能だが、公開ゲートは閉じたままにする。
- `--dangerously-skip-permissions`やbypassPermissionsを使わない。危険操作がブロックされたら回避せずBLOCKERSに残す。

- ランタイム状態（`.autonomous-dev/RUN_STATE.md`・`RUN_COUNTER.json`・`RUNNING.lock`・`STOP`・`RUNNER_EVENTS.md`・`WORKTREE_OWNERSHIP.json`・`logs/*`）とPC固有設定`autonomous/config.local.psd1`はGit管理外。stage/commitしない。共通設定`autonomous/config.psd1`はPC固有値のために編集しない（ADR-011）。
- 作業前の変更確認は`autonomous/worktree-status.ps1`、タスクブランチ遷移は`autonomous/prepare-task-branch.ps1`、main保護ルール確認は`autonomous/check-main-protection.ps1`を使う。自律ランナーはランナー専用worktree（既定`<プロジェクト>-autonomous`、docs/16 §15.6）で動き、利用者の作業ツリーの変更では止まらない。専用worktreeに自律所有でない変更があれば破棄せず隔離して継続する。対話セッション・利用者は専用worktreeを編集しない。`USER_CHANGES`は保護して停止し、現在ブランチが`autonomous/bootstrap-ci`等であることだけを停止理由にしない。保護ルールが`VERIFIED`でなければmergeしない（権限不足を成功扱いにしない）。

- 自律ランナーの初回設定では`autonomous/setup-check.ps1`を最初に実行し、PowerShell 7・Claude CLIの最低バージョン・サブスクリプションOAuth認証・`ANTHROPIC_API_KEY`の不在・Gitのclean状態を確認する。


## 10. GitHubリモート操作の許可境界
- GitHubへのpushとmainへのPR mergeはユーザー許可済み。push先は`autonomous/*`だけ。main統合はPull Request経由のsquash mergeだけ。
- pushは`autonomous/publish-pr.ps1`、mergeは`autonomous/merge-approved-pr.ps1`を通す。直接の`git push`・`git merge`・`gh pr create`・`gh pr merge`は禁止。
- `.claude/settings.json`でBashとPowerShellの両方にdeny/allowルールを設定し、WindowsではPowerShellツールを有効化する。
- required `quality` checkが存在しない/未完了/失敗、PRのbase/headが不正、head SHAが変化、GitHub保護ルールが未設定の場合はmergeしない。
- main direct push、force push、remote branch deletion、`gh pr merge --admin`、Azure公開/課金変更は禁止。
