# TASKS

優先順位順。Claude Codeは依存関係を確認して、実行可能な最上位タスクを1つ選ぶ。ブロックされたタスクで全体を停止せず、独立タスクへ進む。

## Ordered tasks

### T-000A 自律開発環境v0.6.2修正（T-000-BLOCK-001の再発防止）
- Priority: P0
- Status: DONE（2026-12-08 PR #1 squash merge `3027340`、`quality` pass。mergeは`merge-approved-pr.ps1`経由、保護ルールVERIFIED）
- Depends: none
- Branch: `autonomous/T-000A-runtime-state-fix`
- Scope: ランタイム状態のGit管理外化（RUN_STATE追跡解除）、共通/ローカル設定分離、worktree分類（ランタイム／自律記録／利用者変更）、`bootstrap-ci`からのタスクブランチ遷移、main保護ルールの読み取り専用・fail-closed確認、回帰テスト、設計書更新（ADR-011、docs/16 §14.5・§15）
- Acceptance: `autonomous/tests/run-tests.ps1`全Pass、`scripts/validate_project.py` Pass、PRの`quality` Pass、mainへ反映。mainへの反映後にDONE。main保護ルールが`VERIFIED`でない間は自律mergeされないため、利用者がGitHub画面でPRをmergeするか、保護ルール設定後に`merge-approved-pr.ps1`でmergeする

### T-000B merge-approved-pr.ps1のmerge確認不具合修正
- Priority: P0
- Status: DONE（2026-12-08 PR #2 squash merge `e9533b9`、`quality` pass。mergeは`merge-approved-pr.ps1`経由）
- Depends: T-000A
- Branch: `autonomous/T-000B-merge-state-fix`（`prepare-task-branch.ps1`で作成）
- Scope: `gh pr view --json state`はmerge済みPRを`MERGED`と返すが、`merge-approved-pr.ps1`は`CLOSED`を要求していたため、GitHub上のmerge成功後に失敗終了し、ローカルmainへの切替・fast-forwardを行わなかった（PR #1で発生）。`MERGED`（または`CLOSED`かつ`mergedAt`あり）を成功と判定し、反映遅延に短い再確認を入れる
- Acceptance: 回帰テストAR-8を含む全テストPass、PRの`quality` Pass、mainへ反映

### T-000 Git作業基盤・自律開発ブランチの確認
- Priority: P0
- Status: DONE（2026-12-08 PR #3 squash merge `20e9d94`）
- Depends: T-000A（main反映済み）, T-000B
- Scope: 現在のフォルダーがGitHubからcloneされたGitリポジトリであること、初期ベースラインがmainへpush済みであること、`origin`・GitHub CLI認証・default branch=`main`を確認。`autonomous/worktree-status.ps1`で変更を分類し、`USER_CHANGES`ならstage/commit/stash/pushせずBLOCKERSに記録して停止する（ランタイムファイルと`config.local.psd1`はGit管理外で判定対象外。`AUTONOMOUS_RECORDS_ONLY`は持ち越し可）。現在ブランチが`autonomous/bootstrap-ci`等であることは停止理由にしない。`autonomous/prepare-task-branch.ps1 -TaskId T-000 -Slug git-baseline`で`origin/main`から`autonomous/T-000-git-baseline`を作成/再開する
- Acceptance: worktree分類が`CLEAN`または`AUTONOMOUS_RECORDS_ONLY`、`main`の初期ベースラインとGitHub remoteが存在、`gh auth status`成功、default branchが`main`、専用ブランチ上であることを確認。`autonomous/check-main-protection.ps1`で必須3項目（PR必須・required `quality`・force push禁止）が`VERIFIED`であること。推奨2項目（branch deletion禁止・管理者バイパス禁止）は警告として記録。`UNVERIFIABLE`/`INCOMPLETE`/`NOT_CONFIGURED`ならpush/PR作成は可能でもmain mergeは行わずBLOCKERSに残す（権限不足を成功扱いにしない）。初回baseline pushは利用者が一度だけ行う。以降の自律push/PR/mergeはADR-012・ADR-011とdocs/16に従う

### T-001 初期設計と質問バンクの整合レビュー
- Priority: P0
- Status: DONE（2026-12-08 PR #4 squash merge `5fd8cdf`）
- Depends: T-000
- Scope: `01`〜`16`、`CLAUDE.md`、質問バンクの相互整合、ID、数式、用語、MVP範囲を検査し、矛盾を修正
- Acceptance: 文書間矛盾一覧と修正結果を`.autonomous-dev/reviews/`に記録。質問36問・各6問・コードR/I/A/S/E/C・上位2タイプを機械検証

### T-002 QBank-0.1の質問品質レビュー
- Priority: P0
- Status: DONE（2026-12-08 PR #5 squash merge `5969d47`。修正案の採否はユーザー判断でQBank-0.2待ち）
- Depends: T-001
- Scope: 36問の読みやすさ、複数概念の混在、タイプ間の重複、能力/経験を問う表現、未成年にも理解しやすい語彙を評価
- Acceptance: 36問すべてのレビュー結果、修正案と根拠を記録。既存検査の質問文を転載・翻訳・言い換えしない。標準化妥当性を主張しない

### T-003 RIASEC診断30種類の結果コンテンツ初稿
- Priority: P0
- Status: DONE（2026-12-08 PR #7 squash merge `ca3318d`。名称・文言の採否はユーザーレビュー）
- Depends: T-001
- Scope: 上位2タイプの順序付き30コードに対し、名称、短い紹介、興味傾向、活動例、自己理解の問いを作成
- Acceptance: 30コード（6×5、同一タイプ重複なし）を網羅。1位/2位を逆にした説明を区別。職業適性・能力・人格を断定しない

### T-004 Next.js Static Export開発基盤
- Priority: P1
- Status: DONE（2026-12-08 PR #8 squash merge `8f32cb3`）
- Depends: T-001
- Scope: Next.js + TypeScript + CSS Modules、静的出力、lint/typecheck/test/build、GitHub ActionsのCIを構築
- Acceptance: ローカルbuildが成功し`out/`を生成。サーバー機能・DB・業務API・認証を追加しない。`out/`サイズを計測

### T-005 共通レイアウト・トップ・タイプ紹介
- Priority: P1
- Status: DONE（2026-12-08 PR #9 squash merge `b06bf91`）
- Depends: T-004
- Scope: M&U法人名とサービス名RIASEC診断を混同しない表記、トップ、6タイプ紹介、免責・プライバシーのページ
- Acceptance: モバイル/デスクトップ表示、アクセシビリティの基本テスト

### T-006 診断UIとsessionStorage
- Priority: P1
- Status: DONE（2026-12-08 PR #10 squash merge `9344d74`。QBank-0.1の質問文をそのまま使用し、QBank-0.2採否後に`docs/14`と`src/content/questions.ts`を同期する）
- Depends: T-002,T-004
- Scope: 36問、5段階、進捗、前後移動、入力検証、sessionStorage復元/消去
- Acceptance: 同一タブ再読み込み復元、完了/再診断で消去、回答内容をネットワーク送信しないテスト

### T-007 採点・順位・上位2タイプ判定
- Priority: P1
- Status: DONE（2026-12-08 PR #11 squash merge `f5d7719`）
- Depends: T-002,T-006
- Scope: 6問平均を0〜100へ変換し、丸め前スコアの順位、同点時R>I>A>S>E>Cの固定順で上位2つを選ぶ。同点フラグを結果に保持
- Acceptance: 36問テストケース、同点・小数差・0/100境界、2文字コードが常に生成されることを検証

### T-008 結果画面・30種類の説明
- Priority: P1
- Status: DONE（2026-12-08 PR #12 squash merge `d7c4ff1`）
- Depends: T-003,T-007
- Scope: 6タイプスコア、2文字コード、1位キャラクター、2位の補助表現、30種類の説明
- Acceptance: 30組み合わせを網羅。キャラクター差分を30体追加しない

### T-009 キャラクター個別素材・カード画像
- Priority: P2
- Status: DONE（2026-12-09 PR #15 squash merge `b0fde9f`。run 13がmain上に残した未コミット作業を`autonomous/T-009-character-card`へ移して統合。T-009-BLOCK-001は解消）
- Depends: T-005,T-008
- Scope: 提供された集合画像の構図/色/輪郭を維持した6体個別素材の切り出し方針、1080×1350カード、PNG保存
- Acceptance: 原本を保持、造形変更なし、各キャラクターを個別表示できる。権利確認前は公開素材とみなさない

### T-010 Application Insights固定イベント
- Priority: P1
- Status: DONE（2026-12-08 PR #14 squash merge `a8ecf76`。`card_save`はT-009で接続）
- Depends: T-004,T-006
- Scope: ページビュー、診断開始、完了、カード保存等の固定イベント。Cookie/SDKストレージ無効化
- Acceptance: 回答・スコア・2文字コードを送らない。ローカル設定で接続文字列がない場合もアプリが正常動作。Azureリソース作成・課金は行わない

### T-011 品質・アクセシビリティ・プライバシー検証
- Priority: P1
- Status: DONE（2026-12-10 PR #38、`0ea3436`。Playwright 18件Pass、未実施項目はtest_results参照。PR #36はmainと競合したため、T-030の再構築処理で`autonomous/T-011-quality-a11y-privacy-2`として最新mainへ再適用し、#36は置き換えとしてclose）
- Depends: T-005〜T-010, T-015, T-020, T-023, T-024
- Scope: Vitest、Playwright、モバイル幅、キーボード、コントラスト、外部通信、依存監査、`out/`容量
- Acceptance: テスト結果を記録し、重大問題を解消。未実施テストはPassにしない

### T-012 権利調査の未解決事項整理
- Priority: P0
- Status: DONE（2026-12-08 PR #13 squash merge `aa656e1`。LC-001〜LC-008自体は人手待ちで未完了）
- Depends: T-001
- Scope: LC-001〜LC-008の根拠を更新し、J-PlatPat/商号/画像生成元など人手確認が必要な項目を特定
- Acceptance: 調査済みと未確認を分離し、公式出典と調査日を記録。商標・法的クリアランスをAI判断で「問題なし」にしない

### T-013 公開準備（人手判断が必要なため自動完了禁止）
- Priority: P3
- Status: BLOCKED
- Depends: T-011,T-012
- Scope: Azureリソース作成、ドメイン、料金・規約、権利ゲート、公開内容の最終判断
- Acceptance: ユーザーが確認・実行するまで公開しない
- 2026-12-11: リポジトリ側の準備（手順書・デプロイ設定・検証）はT-038で完了。T-013の残りは利用者の操作と判断だけ: Azureログイン/サブスクリプション確認、Static Web Apps Free作成、デプロイトークンのSecret登録（docs/20 §2〜§5、B-005）、公開判断後の`AZURE_SWA_DEPLOY_ENABLED=true`と初回デプロイ確認（docs/20 §7、B-006・B-004・LC-008）。Statusは変更しない

## 2026-12-09 全面改善（利用者承認 D1〜D10、提案書「RIASEC診断 全面改善提案」）
改修の正本は`docs/18_redesign_plan.md`（T-025で作成）。「対話」と記したタスクは利用者との対話セッションのClaude Codeが実施中のため、ランナーは着手しない。

### T-014 自律ランナー停止の再発防止（対話）
- Priority: P0
- Status: DONE（2026-12-09 PR #17 `ea66c1b`、追補PR #18 `fae975b`。ランナー回帰テスト21件pass）
- Scope: main上のEdit/WriteをPreToolUse hookで拒否、run変更のハッシュ所有記録と`prepare-task-branch`での持ち越し、ログのUTF-8化、ADR-011改訂、回帰テスト
- Acceptance: 利用者変更の保護停止を弱めない。既存回帰テストを維持し新規テストを追加

### T-015 プライバシー文とApplication Insightsのリファラー修正（SRC-002）
- Priority: P0
- Status: DONE（2026-12-09 実装・ローカルテストPass、PR merge後に確定）
- Depends: なし
- Scope: `trackPageView`に`refUri: ""`を渡しリファラーを送らない。`src/app/privacy/page.tsx`の「導入予定」表現を実装状態に合わせ、SDKが付与するブラウザー情報・IP由来の地域情報の扱いを記載。タブ複製時のsessionStorage複製を注記
- Acceptance: テストでrefUri空を確認。回答・スコア・コードを送らない設計を維持

### T-016 文書整合性修正（DOC-FIX）
- Priority: P1
- Status: DONE（2026-12-09 PR #23 squash merge `610da28`）
- Depends: なし
- Scope: 提案書§3の「修正する」項目。ADR-007重複→GitHub側をADR-012へ振り直し参照更新（12:77, DECISIONS:36, TASKS:28）、03:26のU-009誤参照を新U-IDへ、U-014のドメイン部分分離、U-015/U-016欠番注記、docs/10にFR→設計→src→テスト対応表、docs/12にPhase状態欄と§番号修正、CHANGELOG見出し統一、ADR-004/005の状態と実装差異をrecordsへ記録、docs/15 §7に確認者・確認日・証跡列とT-012区分の統合、FILE_INDEX/README/work_log更新、07にALG-0.1明記
- Acceptance: 仕様を変えない。validate_project.py pass

### T-017 テスト強化（SRC-003/004、2-4）
- Priority: P1
- Status: DONE（2026-12-09 PR #24 squash merge `cf94ff4`）
- Depends: なし
- Scope: results.testで5項目すべてをdocs/17と照合し全項目非空検査、30コードのResult描画テスト、questions.testでID形式`Q-{type}-NN`・typeCode妥当性・docs/14との本文/順序同期、固定fixtureによる採点回帰テスト、docs/10へテストID登録。validate_project.pyで完了LCに確認者と証跡があることを検査
- Acceptance: 既存テストを壊さない。QBank-0.2（T-018）との競合時は後勝ちで同期

### T-018 質問バンクQBank-0.2と回答尺度変更（対話）
- Priority: P1
- Status: DONE（2026-12-09 対話セッション。ADR-013、sessionStorage v2。PR merge後に反映）
- Scope: 提案書§5の36問と「あてはまる」尺度。docs/14, 07, 10, ADR, questions.ts

### T-019 デザインシステム（トークン・共通部品）
- Priority: P1
- Status: DONE（2026-12-09 PR #25 squash merge `17b0213`。ScoreBarはT-023で実装。ProgressBar/ScaleInput/DialogはT-020で実装）
- Depends: T-025
- Scope: `docs/18` §3。`src/styles/tokens.css`、`next/font`による書体、`src/components/ui/`の共通部品、既存CSS Modulesの直書き色をトークンへ置換、トップ・タイプ紹介を§4どおりに更新（キャラクター画像はT-021完了前は現行素材で可）
- Acceptance: コントラストAA、44pxタップ領域、reduced-motion対応、lint/typecheck/test/build pass

### T-020 診断UI 6問×6ページ
- Priority: P1
- Status: DONE（2026-12-09 実装・ローカルテストPass、PR merge後に確定。診断完了演出は未実装でT-023と併せて実施）
- Depends: T-018, T-019, T-025
- Scope: `docs/18` §5（ScaleInput、未回答案内、固定バー、進捗、sessionStorage v2、開始・完了画面）
- Acceptance: キーボードのみで完走、未回答で進めない、再読み込み復元、テスト追加

### T-021 キャラクター透過PNGとAの猫差し替え（対話）
- Priority: P1
- Status: DONE（2026-12-09 対話セッション。MU-D033。LC-006未解消のため公開不可は変わらない。2026-12-10訂正: 旧表記LC-001は誤り）

### T-022 結果コンテンツContentDraft-0.2
- Priority: P1
- Status: DONE（2026-12-10 第4弾E/C 10コードで全30コード完了。PR merge後に確定。UI配線はT-023）
- Depends: T-025
- Scope: `docs/18` §6。`docs/17`をタイプ6本＋組み合わせ30本の2部構成で全面改訂（ContentDraft-0.2）、validate_project.pyとresults.ts/results.testを新構成へ更新。1回のrunで終わらない場合はタイプ部→R/I→A/S→E/Cの順に分割PRでよい
- Acceptance: 全30コード・全ブロックが揃う、禁止表現なし、既存文章の転載なし

### T-023 結果画面リデザイン
- Priority: P1
- Status: DONE（2026-12-10 実装・ローカルテストPass、PR merge後に確定）
- Depends: T-019, T-021, T-022
- Scope: `docs/18` §6.1の画面構成、1位メイン・2位サブのヒーロー、スコアバーのタイプ色化

### T-024 SNS共有カード・OGP
- Priority: P2
- Status: DONE（2026-12-10 実装・ローカルテストPass、PR merge後に確定）
- Depends: T-019, T-021, T-022
- Scope: `docs/18` §7（スコア既定非表示、Web Share、共通OGP、URLに結果コードを含めない）

### T-026 merge済みタスクブランチの再開による自律停止の修正（対話）
- Priority: P0
- Status: DONE（2026-12-10 対話セッション。T-022-BLOCK-001の原因修正。MU-D038）

### T-027 LC-001調査記録・利用者判断によるクローズ（対話）
- Priority: P0
- Status: DONE（2026-12-10 対話セッション。QBank-0.3、MU-D039。LC-002〜LC-008・公開ゲートは変更なし）

### T-028 ブランチ準備処理の再発防止（古いタスクブランチの再開・別worktreeのmain・記録の持ち越し）
- Priority: P0
- Status: DONE（2026-12-10 PR #35 squash merge `8e51fa7`、`quality` pass。T-011を`autonomous/T-011-quality-a11y-privacy`で再開可能にしたことを確認）
- Scope（追加 2026-12-10）: 既存タスクブランチがorigin/mainの祖先で固有コミット0なのに`RESUMED`される問題（T-011-BLOCK-001）。新ブランチをorigin/mainから作成し、古いブランチは変更・削除しない。持ち越す自律記録が切替先でも変わっている場合の`git switch`拒否も解消する
- Scope（当初）: mainが別worktree（ランナーの作業ツリー）でチェックアウト済みのとき、`Invoke-PrepareTaskBranch`のmain fast-forward（`git fetch . origin/main:main`）がgitに拒否され、ローカルmainがorigin/mainと同一でも`STOP_BASE_DIVERGED`になる（2026-12-10 T-027開始時に発生）。mainが別worktreeでチェックアウト済みなら更新を省略する（`Test-BranchCheckedOutElsewhere`を利用）。回帰テストを追加
- Acceptance: 別worktreeでmainがチェックアウト済みでもブランチ作成できる。真の分岐は従来どおり停止

### T-025 改修仕様書docs/18作成（対話）
- Priority: P0
- Status: DONE（2026-12-09 `docs/18_redesign_plan.md`）

## Task status values
- TODO: 未着手
- IN_PROGRESS: 作業中
- DONE: 完了・テスト済み
- BLOCKED: 依存/人手待ち
- DEFERRED: 理由を記録して保留

### T-029 merge-approved-pr.ps1のgh stderr混入によるJSON解析失敗の修正
- Priority: P0
- Status: DONE（2026-12-10 PR #37、`c7e39a0`）
- Depends: T-028
- Branch: `autonomous/T-029-gh-json-stderr`
- Scope: `gh pr view/checks`の`2>&1`でstderrのhint行がJSONへ混入しConvertFromJsonが失敗する（T-011のPR #36で発生）。成功時はErrorRecordを除外して標準出力のみ解析する。fail-closed動作は変更しない
- Acceptance: ランナー回帰テスト全Pass、PRの`quality` Pass、mainへ反映後にT-011のmergeを再実行

### T-030 自律ランナー停止（2026-12-10 17:20以降）の原因修正
- Priority: P0
- Status: DONE（2026-12-10 PR #39、`24283a5`）
- Depends: T-028, T-029
- Branch: `autonomous/T-030-runner-stall-recovery-2`（`-2`は自分の再構築処理で最新mainへ再適用したもの）
- Scope: (1) run中の持ち越しで更新された自律所有がrun後に外れる不具合、(2) LF/CRLF混在で`--union`がTASKS.mdを重複させる不具合、(3) mainと競合したタスクPRの回復（再構築・置き換え）、(4) run結果判定のテスト化、(5) ランナー作業ツリーの壊れた記録の修復
- Acceptance: 回帰テスト全Pass、PRの`quality` Pass、ランナーが次回確認で`USER_CHANGES`にならず次タスクへ進む

### T-031 LC-002 出典・非公式表示（全ページ共通フッター）
- Priority: P0
- Status: DONE（2026-12-10 PR #40、`98efdfb`）
- Branch: `autonomous/T-031-lc002-footer-notice`
- Scope: 利用者指定の文言を全ページ共通フッターへ表示（運営者名・M&Uなし）。表示確認後にLC-002をCLOSED。他のLC・公開ゲートは変えない
- Acceptance: 文言完全一致（Vitest）、全ページ表示（Playwright）、axe違反0、記録・docs/15更新

### T-032 LC-003 クローズ記録
- Priority: P0
- Status: DONE（2026-12-10 PR #41、`16d9b38`）
- Branch: `autonomous/T-032-lc003-closure-record`
- Scope: 本調査（LC-001のO*NET比較、VRT・SDSの公式公開情報）と利用者の制作経緯の申告に基づきLC-003をCLOSED。未比較範囲・非保証を残す。他のLC・公開ゲートは変えない
- Acceptance: 記録ファイル、docs/15・T-012レビュー更新、validate Pass

### T-033 A（ネコ）画像の差し替え
- Priority: P0
- Status: DONE（2026-12-10 PR #42、`e639f1a`）
- Branch: `autonomous/T-033-cat-image-replacement`
- Scope: 利用者指定の`assets/characters/reference/riasec-cat-color-corrected-reference.png`をAの基準画像とし、Aの派生画像・OGPを再生成。色味・輪郭線・表情・ポーズ・小物を変えない。他5体は一切変えない。原本と履歴を保持、素材台帳を更新。LC-006は別管理
- Acceptance: 残した画素が原本と完全一致、他5体のハッシュ不変、アプリ・結果カード・OGPで表示確認、テストPass

### T-034 自律ランナーの恒久的な停止対策（専用worktree・コード自動更新）
- Priority: P0
- Status: DONE（2026-12-11 PR #44、`da1e2bd`）
- Branch: `autonomous/T-034-dedicated-runner-worktree`
- Scope: 2026-12-11 08:00の停止（利用者ツリーの`AGENTS.md`）の原因対応と、共有ツリー設計の恒久対策。専用worktree、隔離による継続、origin/mainのランナーコード実行と更新時再起動、別worktreeのブランチの再構築、`AGENTS.md`のコミット
- Acceptance: 回帰テスト（E2E含む）全Pass、PRの`quality` Pass、実機でランナーが専用worktreeでrunを開始

### T-035 診断・結果画面・キャラクター素材の表示改善（対話）
- Priority: P1
- Status: DONE（2026-12-11 PR #46、`9aedd96`）
- Branch: `autonomous/T-035-result-character-display`
- Scope: 回答中のキャラクター非表示、6体の表示用PNGの800×800正方形統一、結果画面・共有カードの1位メイン/2位モチーフ表現、タイプ表示名の名詞化と30コードの組み合わせ名（docs/17 §2.1、docs/18 §6.3・§8）
- Acceptance: Vitest・Playwright・lint・typecheck・build・validate_project Pass、30コードの結果画面（360px/1280px）と共有カードの目視確認、PRの`quality` Pass

### T-036 LC-004 M&Uの商号・商標調査（対話）
- Priority: P1
- Status: DONE（2026-12-11 PR #47、`6c3f71b`。調査記録の作成タスク。LC-004は同日T-037で利用者判断による残存リスク受容としてCLOSED）
- Branch: `autonomous/T-036-lc004-mu-clearance`
- Scope: M&U維持方針（利用者決定済み）を前提に、商号（法務省資料・商業登記法27条）、文字商標（J-PlatPat、候補5741249/5687845/4679154/7000656）、ロゴ図形商標（WIPO Global Brand Databaseの画像検索、図形等分類）を調査し、`.autonomous-dev/reviews/rights/LC-004_m_u_name_and_logo_clearance.md`に記録。LC-005・LC-007は別項目としてOPEN維持
- Acceptance: 実施済み/未実施の調査を区別して記録。重大な懸念がなければ残存リスクを明記してLC-004をCLOSED、あればOPENのまま専門家確認事項を記録

### T-037 LC-004〜LC-007の利用者判断によるクローズ記録（対話）
- Priority: P1
- Status: DONE（2026-12-11 PR #48。merge後のmainコミットはgit logで確認）
- Branch: `autonomous/T-037-lc004-007-user-closure`
- Scope: LC-004（J-PlatPat検索結果の記録と残存リスク受容）、LC-005（先行商標・指定役務の記録、学術名称とブランドの区別、残存リスク受容）、LC-006・LC-007（ChatGPT生成物の利用条件・生成経緯の記録、商用利用の利用者判断）をCLOSED。LC-008・B-003（設立時の商号調査）・B-004〜B-006・公開ゲートは変更しない
- Acceptance: 各記録に確認範囲・未確認事項・利用者判断・法的保証でない旨を明記。docs/15・BLOCKERS・TASKS等に矛盾なし。validate_project Pass

### T-038 公開準備: Azure Static Web Appsデプロイ設定と手順書（対話）
- Priority: P1
- Status: DONE（2026-12-11 PR #49。CI quality pass（Linux E2E 24件、out/ 12.24MiB・420ファイル）、PRではdeployがskipping）
- Branch: `autonomous/T-038-azure-swa-deploy-setup`
- Scope: 現在のPC環境の動作確認（再構築しない）、`ci.yml`にゲート付きdeployジョブとE2Eを追加、`public/staticwebapp.config.json`、`validate_project.py`のデプロイ検査、docs/19（開発環境再構築）・docs/20（Azure構築・初回デプロイ）・docs/21（運用・復旧）、ADR-014。Azureリソース作成・Secret登録・デプロイ有効化・公開は対象外（T-013、B-005、B-006）
- Acceptance: ローカルでlint・型・単体・ビルド・E2E・validate pass。ワークフローの条件でPR・無効時にdeployしないことを確認。CIのquality pass

### T-039 Application Insights接続の配線（利用者判断待ち）
- Priority: P3
- Status: BLOCKED（B-005: リソース作成・課金条件の利用者承認が必要）
- Depends: T-038
- Scope: 接続文字列をRepository Variableとしてmainのデプロイ用ビルドだけに渡す。E2Eの外部通信なしテストとの整合（計測なしビルドでE2E、計測ありビルドの扱い）。プライバシーポリシーとの整合。日次上限・予算アラートは利用者が設定
- Acceptance: 回答・スコア・2文字コードを送らないこと、Cookie・SDKストレージ無効を自動テストで確認
