# PROGRESS

- Project: RIASEC診断
- Updated: 2026-12-11（T-038 対話セッション）
- Main: `6d9c239`（T-037 PR #48まで反映）
- 自律ランナー: Task Scheduler `MU-Autonomous-Dev`（08:00〜22:00、30分ごとのトリガー、実行中は新規起動を無視）。T-034（PR #44）以降はランナー専用worktree（既定`C:/work/riasec-diagnosis-autonomous`）でorigin/mainのランナーコードを実行する（docs/16 §15.6）。2026-12-11 09:03時点は自律実行可能なタスクがなく待機（残りはT-013のみ）。T-035/T-036は対話セッションで実施
- GitHub: `autonomous/*`のpushとPR経由のsquash mergeを`publish-pr.ps1`/`merge-approved-pr.ps1`で実施（利用者許可済み）。main保護ルールはVERIFIED
- Completed: T-000〜T-012、T-014〜T-037（各PRはTASKS参照）。改修（docs/18）: デザインシステム、6問×6ページ、結果コンテンツ全30コード、結果画面、共有カード・OGP、キャラクター透過、E2E・品質検証（T-011、PR #38）、結果画面の1位キャラクター＋2位モチーフ（T-035）
- Active: T-038（Azure Static Web Appsデプロイ設定と手順書、対話）
- Next: 利用者のAzure操作（docs/20 §2〜§5: ログイン・サブスクリプション確認、Static Web Apps Free作成、Secret登録）。公開前に残るのはLC-008、B-003（設立時の商号調査）、B-004、B-006、T-013（公開判断）。T-039（Application Insights配線）は利用者判断待ち。自律ランナーが着手できるタスクはなし
- Blocked: T-013（公開準備、人手判断）。T-011-BLOCK-001〜003、RUNNER-STALL-20261210はCLOSED
- Release gate: CLOSED（LC-001〜LC-007は利用者判断でCLOSED: LC-001〜003は2026-12-10、LC-004〜007は2026-12-11。いずれも法的保証ではない。LC-008未解決、B-003（商号調査のみ）・B-004〜B-006 OPEN）
- Human review: 毎朝にPROGRESS/DAILY_REPORT/BLOCKERS/差分を確認

## フェーズ進捗（docs/12）
- Phase 0〜1（設計・開発基盤）: 完了
- Phase 2〜4（診断UI・採点・結果・カード・解析イベント）: 完了。docs/18の改修（T-019〜T-024）も完了
- Phase 5（品質検証）: 完了（T-011 PR #38）
- Phase 6（公開準備）: 人手判断待ち（T-013 BLOCKED）
- Phase 7（公開）: 自動実行禁止

## 2026-12-10 T-011 再構築（対話セッション）
- PR #36（`autonomous/T-011-quality-a11y-privacy`）が`DAILY_REPORT.md`でmainと競合（T-011-BLOCK-003）。T-030の`prepare-task-branch`再構築処理で`autonomous/T-011-quality-a11y-privacy-2`を最新`origin/main`（`c7e39a0`）から作成し、2コミットを再適用（DAILY_REPORTは両側の追記を保持、競合マーカーなし）。
- テスト（再構築後のブランチ、別worktreeで`npm ci`）: tsc・lint Pass、Vitest 91件Pass、build Pass、Playwright 18件Pass、`validate_project.py` Pass。

## 2026-12-10 T-030 自律ランナー停止の原因修正（対話セッション）
- 原因（ログ・manifest・reflog・merge入力の再現で確認）: (1) 所有ハッシュの更新後にrun後判定が所有を外した、(2) LF/CRLF混在で`--union`がTASKS.mdを重複、(3) PR #36がmainと競合し回復手段がなかった。詳細はBLOCKERS RUNNER-STALL-20261210。
- 変更: `AutonomousCommon.ps1`（`Update-WorktreeOwnership -PreviousOwned`、`Merge-TextThreeWay`、`Invoke-ReplayOntoBase`、`Close-SupersededPullRequest`、`Get-RunOutcome`、再構築処理）、`autonomous-dev.ps1`、`prepare-task-branch.ps1`、`publish-pr.ps1`、テスト。
- 実証: T-011（PR #36）をこの処理で`-2`へ再構築しPR #38でmerge、T-030自身も`-2`へ再構築。
- テスト: `autonomous/tests/run-tests.ps1` 38件Pass。

## 2026-12-10 T-031 LC-002 出典・非公式表示
- 全ページ共通フッターに利用者指定の文言を追加し、LC-002を利用者判断済みとしてCLOSED。記録`.autonomous-dev/reviews/rights/LC-002_theory_attribution.md`。
- テスト: tsc・lint Pass、Vitest 93件Pass、build Pass、Playwright 23件Pass（新規5件: 各ページのフッター表示）、validate_project Pass。360px/1280pxの目視確認済み。

## 2026-12-10 T-032 LC-003 クローズ記録
- LC-003を利用者判断済みとしてCLOSED。記録`.autonomous-dev/reviews/rights/LC-003_content_derivation.md`。未比較範囲（VRT・SDSの有償・非公開資料、O*NETの他の版、結果説明の網羅的比較）と非保証を明記。
- テスト: 文書のみ。validate_project Pass、`git diff --check`異常なし。

## 2026-12-10 T-033 A（ネコ）画像の差し替え
- 利用者指定の新基準画像（利用者提供の透過PNG。指定パスに未配置だったため、添付の`riasec_pose_original_colors_transparent.png`をバイト一致で指定パスへ保存）からAだけを切り出し、cutout・primary・OGPを再生成。
- 検証: 残した画素は原本とRGBA完全一致（不一致0）、縁の半透明を保持、他5体はSHA-256不変。結果画面（390px）・共有カード（保存PNG）・OGP・タイプ紹介で表示を目視確認。
- テスト: tsc・lint Pass、Vitest 98件Pass、build Pass、Playwright 23件Pass、validate_project Pass。

## 2026-12-11 T-034 自律ランナーの恒久的な停止対策
- 原因: 08:00の起動直後、利用者ツリーの未追跡`AGENTS.md`（`next dev`が自動生成）を利用者変更と判定し待機。前日と同じ「共有ツリーの変更で止まる」構造。
- 対策: 専用worktreeでのClaude実行、想定外の変更の隔離による継続、origin/mainのランナーコード実行と更新時再起動、別worktreeでチェックアウト中のブランチの再構築、`AGENTS.md`のコミット。
- テスト: `autonomous/tests/run-tests.ps1` 46件Pass（エンドツーエンドAR-8hを含む）。

## 2026-12-11 T-035 診断・結果画面・キャラクター素材の表示改善（対話セッション）
- 回答中のキャラクター非表示、表示用PNGの800×800正方形統一、結果画面・共有カードの1位キャラクター＋2位モチーフ、表示名の名詞化と30コードの組み合わせ名。詳細はDAILY_REPORT・docs/18 §6.3・§8。
- PROGRESS冒頭の古い記載（main `e639f1a`、T-011の次回実施予定、2026-12-10のランナーPID）を最新のmain・TASKSに合わせて修正（過去の履歴は削除していない）。

## 2026-12-11 T-036 LC-004 M&Uの商号・商標調査（対話セッション）
- 商号: 商業登記法27条・会社法8条を原文確認、既存4社の所在地が異なるとの利用者回答を記録。設立予定地未確定のため正式調査は設立時。
- ロゴ: WIPO Global Brand Databaseに原本PNGをアップロードして画像検索。図形商標「MU」（MU Research Institute AB、国際登録1673418、日本登録2023-12-08、第35類、称呼エムユウ）を確認。
- J-PlatPatはメンテナンス中で未実施。LC-004はOPEN（専門家確認）。記録: `.autonomous-dev/reviews/rights/LC-004_m_u_name_and_logo_clearance.md`。

## 2026-12-11 T-037 LC-004〜LC-007の利用者判断によるクローズ記録（対話セッション）
- LC-004: 利用者提出のJ-PlatPat検索結果を記録し、残存リスク受容でCLOSED。LC-005: 先行商標 第5093895号・第5093896号（株式会社リアセック）と指定役務の近接性を記録し、サイト名維持・残存リスク受容でCLOSED。LC-006・LC-007: ChatGPT生成物（利用者申告、2ファイルでOpenAI署名のC2PA情報を確認）とOpenAI利用条件を記録し、商用利用の利用者判断でCLOSED。
- B-001・B-002 CLOSED、B-003は設立時の商号調査のみ残してOPEN。公開ゲートは閉じたまま。

## 2026-12-11 T-038 Azure Static Web Appsデプロイ設定と手順書（対話セッション）
- `ci.yml`: qualityにE2E（同梱Chromium）・`out/`必須ファイル確認を追加。ゲート付きdeployジョブ（`needs: quality`、mainのpush/手動実行、`vars.AZURE_SWA_DEPLOY_ENABLED == 'true'`、ビルド済み`out/`をアップロード）。初期状態ではデプロイしない。
- `public/staticwebapp.config.json`、`validate_project.py`のデプロイ検査、docs/19・20・21、ADR-014。
- T-013はBLOCKEDのまま（Azure操作と公開判断が利用者に残る）。B-005はOPEN（リソース未作成）。公開ゲートは閉じたまま。
