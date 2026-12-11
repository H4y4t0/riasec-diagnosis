<!-- Project: RIASEC診断 / Version: 0.6.2-draft / Updated: 2026-12-08 -->
# ドキュメント変更履歴

## 2026-12-07 - 0.1.0-draft
- 初期要件・設計ドキュメント一式を作成。
- 既存キャラクター資料の所在を確認し、6タイプと造形ルールを反映。
- MVPはDB/APIなし・クライアント内診断を推奨案として記載。ユーザー承認前の確定仕様ではない。

## 2026-12-07 - 0.3.0-draft
- 36問・5段階回答・上位2タイプを基本仕様に反映。
- Azure Static Web Apps Free、Next.js静的エクスポート、Application Insightsを候補として整理。
- 中高生を対象から除外しない方針を反映。
- サービス名「RIASEC診断」と法人設立予定名称「M&U」を区別。
- Holland理論と具体的な検査コンテンツの権利を区別する初期調査を追加。

## 2026-12-07 - 0.4.0-draft
- 各タイプ6問、タイプ別平均点を0〜100点に正規化する採点式、丸め前スコア順位、固定順タイブレークを確定事項として反映。
- Next.js Static Export + Azure Static Web Apps Free、Application InsightsのCookieなし・固定イベント方式を承認済み設計として反映。
- 診断途中の回答をsessionStorageへ一時保存する仕様を反映。
- 質問ごとの作成意図・参考文献管理は行わず、参考文献を文書単位で一括管理する方式に変更。
- `14_question_bank.md`を追加し、RIASEC独自質問36問の初稿QBank-0.1を作成。
- `15_rights_research.md`を追加し、Holland理論、O*NET、SDS、JILPT VRT、日本の著作権・商標・商号、画像生成サービスの利用条件を予備調査。
- キャラクター集合画像・M&Uロゴ原本・高解像度化候補を別資産として同梱。原本と派生版を分離。
- 法人名M&Uとサービス名RIASEC診断を分離し、M&Uを法人設立予定名称として記録。
- 権利・商標・素材利用条件の確認を公開前必須ゲートとして設定。
- 36問のID・タイプ数・表示順・重複を機械検査し、各タイプ6問・合計36問であることを確認。
- 法的クリアランス、質問文レビュー、心理測定上の信頼性・妥当性検証、実装・公開は未完了として明記。

## 2026-12-07 - 0.5.0-draft
- 既存のシステム開発で利用中の自律運用パターン（TASKS/PROGRESS/BLOCKERS/DECISIONS/DAILY_REPORT、状態マーカー、停止スイッチ、二重起動防止、再試行、30分ごとの再起動）をM&U向けに追加。
- 日中の初期稼働時間を09:00〜18:00 JSTとし、Windows Task Scheduler + PowerShell 7ランナーを追加。
- `docs/16_autonomous_development.md`、`.autonomous-dev/`、`.claude/rules/autonomous-development.md`、`autonomous/`を追加。
- v0.5.0時点ではClaude Code Auto Modeを使用し、bypass/skip permissionsを禁止。GitHub push/main mergeは当時の初期方針で禁止（v0.6.1-draftでユーザー許可により変更）。Azureリソース作成・公開デプロイは引き続き自律実行禁止。
- 初回Windows実機テストは未実施と明記。

- 30分間隔トリガーを明示的な複数のDaily Triggerに変更し、日次実行回数をRUN_COUNTER.jsonで永続化。Claude Code v2.1.268以降およびClaude.aiのOAuth認証を起動前に検証する事前確認を追加。Git初期ベースラインとclean worktreeをT-000の前提とし、setup-checkで未準備環境をfailするようにした。自律ランナーの設計レビュー記録を追加。
- Gitの初期化/専用ブランチ確認をT-000として作業キュー先頭に追加。


## 2026-12-07 - 0.6.0-draft
- ユーザー承認によりGitHubへの自律pushとmainへのPR mergeを許可。
- feature branch push、PR作成、required `quality` CI check後のsquash mergeをガードスクリプト経由に限定。
- main直接push、force push、`--admin`、直接mergeは引き続き禁止。
- GitHub CLI/認証/`main` default branchをsetup-checkとrunner startupで確認。
- GitHub Actionsの`quality` CIを追加し、PR merge前の必須確認に使用。


## 2026-12-07 - 0.6.0-draft (GitHub push/merge authorization)
- ユーザー指示によりGitHub feature-branch pushとPR経由main mergeを許可。
- `autonomous/*` branch push + PR + required `quality` pass後のsquash mergeに限定。
- main direct push / force push / remote branch delete / `--admin` / direct mergeは禁止。
- BashとPowerShell両方のpermissionルールを設定し、PowerShellツールを明示的に有効化。
- GitHub Free private repositoryではbranch protectionが利用できないため、required checkがない場合はmerge scriptがfail closed。
- `gh pr checks`のpending時exit code 8を扱い、CI完了まで安全にpollする修正を追加。


## 2026-12-07 - 0.6.1-draft
- ユーザー許可により、日中自律開発で`autonomous/*`ブランチへのGitHub push、PR作成/更新、required `quality`チェック通過後のPR経由`main` squash mergeを許可。
- push/mergeは専用PowerShellガードスクリプトに限定。`main`直接push、force push、直接merge、`--admin`、remote branch deletion、Azure公開・課金変更は禁止継続。
- `docs/WORKFLOW.md`、`.autonomous-dev/DECISIONS.md`等に残っていたv0.5時点の旧禁止方針を履歴として明示し、現行ルールとの矛盾を解消。


## 2026-12-08 - 0.6.2-draft
- T-000-BLOCK-001（初回起動時のdirty判定による停止）の構造的再発防止（ADR-011、`docs/16` §15）。
- ランタイム状態（RUN_STATE/RUN_COUNTER/RUNNING.lock/STOP/RUNNER_EVENTS/WORKTREE_OWNERSHIP/logs）をGit管理外化し、`RUN_STATE.md`の追跡を解除。ランナーは作業記録を書かない。
- 共通設定`autonomous/config.psd1`とPC固有設定`autonomous/config.local.psd1`（Git管理外、allowlist上書き）を分離。
- worktree分類（CLEAN/AUTONOMOUS_RECORDS_ONLY/USER_CHANGES）、`bootstrap-ci`等からのタスクブランチ遷移、読み取り専用・fail-closedのmain保護ルール確認を追加。mergeは保護ルール`VERIFIED`時のみ。
- main保護ルールの必須項目をPR必須・required `quality`・Force Push禁止の3つに整理し、GitHub画面での確認手順を追加（`docs/16` §14.5）。
- ランナー回帰テスト（17件）を追加し、CIの`quality`で実行。mainへのpushでもCIを実行。
- `merge-approved-pr.ps1`がmerge済みPR（gh `state=MERGED`）を失敗と判定していた不具合を修正（T-000B、回帰テストAR-8）。
- T-000A-BLOCK-001: `.claude/settings.json`の`permissions.allow`に、読み取り/ブランチ遷移ガードスクリプト3本（`worktree-status.ps1`、`check-main-protection.ps1`、`prepare-task-branch.ps1`）のBash/PowerShell許可ルール計6件を追加。既存のdeny/allowは変更なし。

## 2026-12-08 - 0.1.0-draft(結果コンテンツ)
- `17_result_content.md`を新規追加（ContentDraft-0.1）。上位2タイプ順序付き30コードの名称・紹介・興味の傾向・活動例・問いの初稿。未レビュー。`scripts/validate_project.py`に30コード網羅と断定表現の検査を追加。

## 2026-12-08 - 0.1.0-draft(開発基盤)
- T-004: Next.js Static Export開発基盤（TypeScript/CSS Modules/ESLint/Vitest）を追加。公開対象の機能は未実装。

## 2026-12-08 - T-006 診断UI
- `/diagnosis`（36問・5段階・sessionStorage一時保存/復元/削除）を実装。質問文はQBank-0.1のまま。設計書の仕様変更はなし。

## 2026-12-08 - T-007
- 採点・順位・同点処理を`src/lib/diagnosis/scoring.ts`に実装（仕様変更なし、docs/07どおり）。

## 2026-12-08 - T-008
- 結果画面（2文字コード・6タイプスコア・30コード説明・同点注記・免責）を実装。`/result`独立ルートは設けず診断画面内で表示（MU-D027）。ブラウザー実機検証はT-011。

## 2026-12-08
- T-012: `docs/15` §8.1にLC整理結果を追記（O*NETライセンス表記不一致、J-PlatPat手順）。詳細は`.autonomous-dev/reviews/T-012_rights_open_items.md`。

## 2026-12-08 - T-010
- Application Insights固定イベント実装（診断開始/完了、カード保存は定義のみ）。SDKは接続文字列設定時のみ読込、Cookie/ストレージ無効。MU-D028参照。

- 2026-12-08 T-009: 6体個別素材（矩形クロップ、暫定）と1080×1350結果カードPNG保存を実装。docs/records/asset_manifest.md更新。

## 2026-12-09 - T-014
- 自律ランナー停止（T-009-BLOCK-001）の再発防止（ADR-011改訂、`docs/16` §15.3/15.4）。runが残した未コミット変更を記録以外もハッシュで自律所有とし`AUTONOMOUS_CHANGES`としてタスクブランチへ持ち越す。main上の編集をPreToolUse hookで拒否。runログをUTF-8で保存。mainが別worktreeで使用中のときmerge後のローカル切替を省略。ランナー回帰テストAR-3c/AR-3dを追加（20件）。
- T-014追補: `merge-approved-pr.ps1`の別worktree判定がCRLF連結で失敗していたため、判定を`Test-BranchCheckedOutElsewhere`へ移し改行非依存にした（AR-3e）。

## 2026-12-09 - T-025
- `docs/18_redesign_plan.md`（全面改善仕様、利用者承認D1〜D10）を追加。デザイントークン、診断UI（6問×6ページ）、結果コンテンツ構成、共有カード・OGP、キャラクター素材の方針を定義。`.autonomous-dev/TASKS.md`のT-019〜T-024に範囲と受入基準を追記。

## 2026-12-09 - T-018
- 質問バンクをQBank-0.2へ改訂（ADR-013、利用者承認D4）。全36問を日常の場面での気持ちの動きを尋ねる文へ書き換え、回答尺度を「とてもあてはまる〜まったくあてはまらない」に変更。表示順を6問×6ページ（各ページにR/I/A/S/E/Cが1問ずつ）に変更。採点式・タイブレーク・30コードは不変。
- sessionStorageをv2（`questionBankVersion`を保存し、版不一致・旧v1キーは破棄）に変更。
- `questions.test.ts`にdocs/14との本文・順序・ID・尺度の同期、ID形式、ページ構成、能力語の不使用のテストを追加。

## 2026-12-09 - T-021
- キャラクター6体を透過PNG化し、Aを利用者提供の四足の猫へ差し替え（docs/18 §8、利用者承認D7）。新基準画像`riasec-six-characters-four-legged-cat.png`を追加（既存の基準画像は未変更）。
- `scripts/extract_characters.mjs`を追加し、旧`scripts/crop_characters.mjs`と矩形クロップ素材を削除。素材台帳・テスト計画を更新し、`characterAssets.test.ts`を追加。
- DECISIONSの番号重複（MU-D031がT-015とT-018で重複）を解消し、T-018分をMU-D032へ振り直した。

## 2026-12-09 - T-016
- ADR-007重複をADR-012へ振り直し、U-018/U-019追加、docs/10対応表、docs/12 Phase状態、docs/15 LC証跡列、docs/07 ALG-0.1を追記。

## 2026-12-09 - T-019
- デザインシステムを実装（`src/styles/tokens.css`、`src/components/ui/`、`next/font`）。タイプ色の正本を`types.ts`へ集約。トップ・タイプ紹介を`docs/18` §3/§4に更新。`ui.test.tsx`追加。

## 2026-12-09 - T-020
- 診断UIを開始画面＋6問×6ページへ更新（docs/18 §5）。docs/10に自動テストと未実施の実ブラウザー確認を追記。

## 2026-12-10 - T-026
- 自律ランナー停止の修正: `prepare-task-branch`がsquash merge済みのタスクブランチを再開し、pushがnon-fast-forwardで拒否されて2026-12-09 16時以降の全実行が`STOP_BLOCKED`になっていた（T-022-BLOCK-001）。merge済みPRのブランチを引退扱いにし、新ブランチ（必要なら番号付き）へ未mergeコミットを持ち越すよう変更。
- 回帰テストAR-5c/5dを追加（23件）。docs/16 §15.4、docs/10、ADR-011追補を更新。

## 2026-12-10 - T-027
- LC-001（質問文と既存検査の類似）を利用者判断済みとしてCLOSED。調査記録`.autonomous-dev/reviews/rights/LC-001_question_similarity.md`を新規作成（O*NET Interest Profiler Short Form公開60項目との比較、VRT・SDSは全項目照合未実施の限界、利用者の制作経緯の申告、残存リスク）。専門家確認・法的保証ではない。
- 質問バンクをQBank-0.3へ更新: Q-R-03（家電の修理→物を扱いやすく工夫）とQ-C-04（誤字・抜けの見直し→決められた項目のそろいを確認）を修正、Q-R-02は維持。ID・測定タイプ・表示順・尺度・採点式は不変。sessionStorageのスキーマ・キーは変えず、版不一致の保存データは既存仕様どおり復元しない。
- `docs/14`・`07`・`11`（ADR-013追補）・`12`・`15`、`T-012`レビュー、`references.md`（REF-022）を更新。
- 訂正: キャラクター画像の公開不可の理由を「LC-001」と記載していた箇所（`docs/18` §8、素材台帳、TASKS）を正しいゲートLC-006へ訂正。LC-002〜LC-008の状態は変更していない。

## 2026-12-10 - T-028
- `prepare-task-branch`の再発防止: (1) origin/mainより古く固有コミットのないタスクブランチを再開しない（T-011-BLOCK-001: 古い`autonomous/T-011-quality-verification`が再開され、`git merge --ff-only`がdenyルールで止まった）。(2) mainが別worktreeでチェックアウト済みでも誤った`STOP_BASE_DIVERGED`にしない。(3) 自律所有の未コミット記録が切替先でも変わっている場合に3-way mergeで持ち越す（従来は`git switch`が拒否して停止）。
- 回帰テストAR-5e〜5lを追加（31件）。自律記録の持ち越しは`git merge-file --union`（両側の追記を保持）、それ以外のファイルは衝突時に停止。docs/16 §15.4、docs/10、ADR-011追補、PROGRESSを更新。

## 2026-12-10 - T-011
- 品質検証: Playwright E2E（`e2e/`、18件）とaxe-core検査を追加。`docs/10_test_plan.md`・`docs/records/test_results.md`を更新。

## 2026-12-10 - T-030
- 自律ランナー停止（2026-12-10 17:20以降）の原因修正: run中に持ち越した自律記録の所有をrun後に外していた不具合、LF/CRLF混在で`--union`がTASKS.mdを重複させた不具合、mainと競合したPRから回復できない問題（T-011-BLOCK-003）。
- `prepare-task-branch`がmainより遅れたタスクブランチを`-N`へ再構築（固有コミットを再適用）、`publish-pr.ps1`が置き換え元PRをclose。run結果の判定を`Get-RunOutcome`へ分離しテスト可能にした。回帰テストAR-4b・4c・5i（更新）・5m〜5q（38件）。docs/16 §15.3・15.4、docs/10、ADR-011追補。

## 2026-12-10 - T-031
- LC-002を利用者判断済みとしてCLOSED。全ページ共通フッター（`SiteShell`）に利用者指定の出典・非公式表示を追加（運営者名・M&Uなし）。記録`.autonomous-dev/reviews/rights/LC-002_theory_attribution.md`。`docs/15`（表・§8.3）、`docs/03`、`docs/10`（E2E-011）、T-012レビューを更新。LC-003〜LC-008・公開ゲートは不変。

## 2026-12-10 - T-032
- LC-003を利用者判断済みとしてCLOSED。記録`.autonomous-dev/reviews/rights/LC-003_content_derivation.md`（確認範囲: O*NET公開60項目=LC-001、VRT・SDS=公式公開情報、サイトの図表・素材の検索。利用者申告: 36問・結果説明30件の独自作成。未比較範囲と非保証を明記）。`docs/15`（表・§8.4）、T-012レビューを更新。LC-004〜LC-008・公開ゲートは不変。

## 2026-12-10 - T-033
- A（ネコ）の基準画像を利用者指定の`riasec-cat-color-corrected-reference.png`へ差し替え、Aの透過PNG（cutout・primary）とOGPを再生成。色味・輪郭線・表情・ポーズ・筆は変更なし（残した画素は原本と完全一致、縁の半透明も保持）。他5体はバイト一致で不変（テストで固定）。`extract_characters.mjs`に`ONLY`指定と`keepEdgeFringe`を追加。素材台帳・docs/18 §8を更新。LC-006は別管理のまま。

## 2026-12-11 - T-034
- 自律ランナー停止（2026-12-11 08:00、利用者ツリーで`next dev`が生成した`AGENTS.md`を利用者変更と判定）の恒久対策: Claude runをランナー専用worktree（既定`<プロジェクト>-autonomous`）で実行し、利用者ツリーの変更では止まらないようにした。専用worktreeの想定外の変更は保持したまま隔離して継続。ランナーコードは`origin/main`から取り出して実行し、更新時は自動で再起動。タスクブランチが別worktreeでチェックアウト中なら`-N`へ再構築。Next.jsが生成する`AGENTS.md`をコミット。
- 回帰テストAR-8a〜8h（46件）。docs/16 §15.3・§15.6、docs/10、ADR-011追補、CLAUDE.md §9。

## 2026-12-11 - T-035
- 質問回答中の画面からキャラクター表示を削除（開始画面は維持）。
- 6体の表示用PNGを800×800の正方形透過PNGに統一（原寸1:1・足元の共通基準線。造形・色は不変、画素は切り出しと完全一致）。
- 結果画面・共有カードを「1位=キャラクター＋タイプ色、2位=動物なしのモチーフ＋タイプ色」に変更（docs/18 §6.3）。
- タイプ表示名を名詞（実践家・探究家・表現者・支援者・推進者・整理者）にし、30コードの名称を「{2位の添え方}の{1位の表示名}」へ変更（docs/17 §2.1）。

## 2026-12-11 - T-036
- LC-004（M&Uの商号・商標）を調査。商業登記法27条・会社法8条の原文、既存4社の所在地が異なるとの利用者回答、WIPOロゴ画像検索の結果（図形商標「MU」、国際登録1673418・日本登録・第35類）を記録。LC-004はOPEN（専門家確認・J-PlatPat検索が必要）。docs/15 §7・§8.5、references REF-023〜026。

## 2026-12-11 - T-037
- LC-004（M&U）・LC-005（RIASEC診断）を利用者判断による残存リスク受容としてCLOSED。J-PlatPat検索結果（利用者提出）と先行商標・指定役務を記録。
- LC-006（キャラクター画像）・LC-007（M&Uロゴ）を、ChatGPT生成物の利用条件と生成経緯を記録したうえで利用者の商用利用判断によりCLOSED。
- B-001・B-002 CLOSED、B-003は設立時の商号調査のみOPEN。いずれも法的保証ではなく、公開ゲートは閉じたまま。

## 2026-12-11 - T-038
- `.github/workflows/ci.yml`: qualityにE2Eと静的出力の必須ファイル確認を追加。Azure Static Web Appsへのゲート付きdeployジョブを追加（mainのみ、quality成功後、`AZURE_SWA_DEPLOY_ENABLED=true`のときだけ。初期状態は無効）。
- `public/staticwebapp.config.json`を追加（404、セキュリティヘッダー、静的ファイルのキャッシュ）。
- `scripts/validate_project.py`: デプロイのゲート条件・重複ワークフロー・設定ファイルを検査。
- docs/19（開発環境再構築）、docs/20（Azure構築・初回デプロイ）、docs/21（運用・復旧）、ADR-014を追加。docs/02・docs/10・docs/README・TASKS（T-038、T-039）・BLOCKERS（B-005の準備状況）を更新。
