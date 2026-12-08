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
- Acceptance: worktree分類が`CLEAN`または`AUTONOMOUS_RECORDS_ONLY`、`main`の初期ベースラインとGitHub remoteが存在、`gh auth status`成功、default branchが`main`、専用ブランチ上であることを確認。`autonomous/check-main-protection.ps1`で必須3項目（PR必須・required `quality`・force push禁止）が`VERIFIED`であること。推奨2項目（branch deletion禁止・管理者バイパス禁止）は警告として記録。`UNVERIFIABLE`/`INCOMPLETE`/`NOT_CONFIGURED`ならpush/PR作成は可能でもmain mergeは行わずBLOCKERSに残す（権限不足を成功扱いにしない）。初回baseline pushは利用者が一度だけ行う。以降の自律push/PR/mergeはADR-007（GitHub）・ADR-011とdocs/16に従う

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
- Status: IN_PROGRESS（2026-12-08 実装・ローカルテストPass、PR merge後にDONE）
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
- Status: TODO
- Depends: T-005〜T-010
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

## Task status values
- TODO: 未着手
- IN_PROGRESS: 作業中
- DONE: 完了・テスト済み
- BLOCKED: 依存/人手待ち
- DEFERRED: 理由を記録して保留
