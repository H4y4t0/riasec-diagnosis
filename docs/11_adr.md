<!--
Project: RIASEC職業興味診断サイト
Version: 0.4.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# 11. Architecture Decision Records

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.4.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


# ADR一覧
| ADR | タイトル | 状態 |
|---|---|---|
| ADR-001 | アプリケーション技術スタック | 承認（ユーザー決定） |
| ADR-002 | MVPでDB/APIを持たない | 承認（ユーザー決定） |
| ADR-003 | 静的配信を優先する公開方式 | 承認（ユーザー決定） |
| ADR-004 | 質問・採点定義の管理方法 | 提案（実装済み・形式承認待ち。`docs/records/work_log.md`参照） |
| ADR-005 | 結果カード生成方式 | 提案（実装済み・形式承認待ち。`docs/records/work_log.md`参照） |
| ADR-006 | 診断途中の回答をsessionStorageへ一時保存 | 承認（ユーザー決定） |
| ADR-007 | Azure Static Web Apps Freeによる静的公開 | 承認（ユーザー決定） |
| ADR-008 | アクセス解析にApplication Insightsを使用 | 承認（ユーザー決定） |
| ADR-009 | 上位2タイプを診断コードとして表示 | 承認（ユーザー決定） |
| ADR-010 | 同点時の上位2タイプ抽出 | 承認（ユーザー決定） |
| ADR-012 | GitHub feature-branch pushとPR経由main mergeの自律化（旧称ADR-007（GitHub）。ID重複を振り直し。`docs/records/work_log.md`参照） | 承認（ユーザー決定） |
| ADR-013 | 質問を「ふだんの自分にあてはまるか」形式へ変更（QBank-0.2） | 承認（2026-12-09 利用者） |
| ADR-014 | Azure Static Web AppsへのデプロイをCIの成果物アップロード方式とし、Repository Variableで公開ゲートを設ける | 承認（2026-12-11 利用者指示T-013） |
| ADR-011 | 自律ランナーのランタイム状態・ローカル設定分離とworktree分類 | 承認（2026-12-08 利用者指示に基づく修正） |

## ADR-001: アプリケーション技術スタック
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: 個人開発で、Claude Codeによる継続開発、型安全性、UI構築、将来の拡張余地が必要。
- 選択肢:
  1. Next.js + TypeScript
  2. Vite + React + TypeScript
  3. Astro + Islands
- 採用案: Next.js App Router + React + TypeScript + CSS Modules。Next.js `output: 'export'` によるStatic Export。
- 理由: UI中心の複数ページ構成に適し、静的配信から必要時にサーバー機能へ移行できる。
- トレードオフ: Viteより構成が重く、静的出力時はNext.js機能制約を理解する必要がある。
- 影響文書: 02, 03, 04, 05, 10, 12
- 判断者: ユーザー。承認済み（2026-12-07）。

## ADR-002: MVPでDB/APIを持たない
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: 会員・履歴・分析がMVP対象外で、診断はクライアントで完結できる。
- 選択肢: DB/APIあり / DB/APIなし
- 採用案: MVPではアプリケーション用DB・業務APIなし。
- 理由: 運用・セキュリティ・プライバシー・費用を抑え、必要機能に集中できる。
- トレードオフ: 回答・結果の永続保存、個別結果URL、サーバー集計はできない。
- 影響文書: 01, 02, 04, 05, 06, 09, 10
- 判断者: ユーザー。承認済み（2026-12-07）。

## ADR-003: 静的配信を優先する公開方式
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: MVPは静的コンテンツとクライアント処理で成立する。
- 選択肢: Node.jsサーバー / 静的ホスティング / エッジ機能
- 採用案: Azure Static Web Apps FreeへNext.js Static Export成果物を配置する。
- 理由: 運用負荷とサーバー依存を下げられる。
- トレードオフ: 動的OGP、サーバーAPI、Cookie依存機能に制約。
- 影響文書: 02, 05, 06, 09, 12
- 判断者: ユーザー。承認済み（2026-12-07）。

## ADR-004: 質問・採点定義の管理方法
- ステータス: 提案
- 背景: 質問変更と採点ロジックをテストしやすくし、バージョンを追跡する。
- 選択肢: DB管理 / 外部CMS / Git管理の静的定義
- 採用案: Git管理の静的定義（提案）
- 理由: 質問数が少なく、更新者が開発者本人であるMVPに適する。
- トレードオフ: 非開発者による編集UIはない。
- 影響文書: 02, 04, 06, 07, 10
- 判断者: ユーザー。承認待ち。

## ADR-005: 結果カード生成方式
- ステータス: 提案
- 背景: 利用者が結果を画像保存できる必要がある。
- 選択肢: サーバー画像生成 / DOM-to-image / SVG生成
- 採用案: DOMまたはSVGをブラウザー内でPNG化（提案）
- 理由: サーバー・DB不要で、結果情報を外部送信しない。
- トレードオフ: フォント読み込み、CORS、ブラウザー差異の検証が必要。
- 影響文書: 03, 04, 10, 13
- 判断者: ユーザー。承認待ち。

## ADR-006: 診断途中の回答をsessionStorageへ一時保存
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: 診断中の再読み込みで回答が失われる不便を避ける一方、回答をサーバーへ送信・永続保存しない要件を維持する。
- 選択肢: Reactメモリーのみ / sessionStorage / localStorage / サーバー保存。
- 採用した判断: 同一タブ内の再読み込み復元用にsessionStorageを利用する。診断完了・再診断開始時にドラフトを削除する。
- 採用理由: タブ単位の一時保持で、サーバー送信・長期保存を避けられる。
- トレードオフ: 別端末・別タブへの引継ぎは行わない。ブラウザー設定等で保存に失敗する場合はメモリーのみで継続する。
- 影響文書: 01, 02, 03, 04, 06, 09, 10

## ADR-007: Azure Static Web Apps Freeによる静的公開
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: Azure無料枠を利用し、MVPの静的サイトを低コストで公開する。
- 選択肢: Azure Static Web Apps Free / Vercel / Cloudflare Pages / Azure App Service。
- 採用案: Azure Static Web Apps Free + Next.js Static HTML Export。
- 理由: 100GB/月の帯域幅、SSL、カスタムドメイン2個、GitHub連携等を利用でき、診断をクライアント内で完結できる。
- トレードオフ: FreeプランはSLAなし、容量・帯域上限超過時に配信停止の可能性。SSR/Next.js動的機能をMVPで利用できない。
- 影響文書: 01, 02, 05, 09, 10, 12
- 判断者: ユーザー。承認済み（2026-12-07）。

## ADR-008: アクセス解析にApplication Insightsを使用
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: サイトアクセス数・診断ファネルの把握が重要。
- 選択肢: Azure Application Insights / Google Analytics 4 / 解析なし。
- 採用案: Application Insights JavaScript SDK。Cookie/SDKストレージを無効化し、ページビューと固定イベントだけを収集。回答・スコア・2文字コードは送信しない。
- 理由: Azure中心の構成に統合しやすく、Azure Monitorのデータ取込無料枠を利用できる可能性がある。
- トレードオフ: 無料枠はAzure Static Web Apps Freeとは別。超過時は従量課金。Cookie無効化ではユニークユーザー・セッションの推計精度が下がる。IPの一時処理や地域推定、保持・国外移転の確認が必要。
- 影響文書: 01, 02, 09, 10, 12
- 判断者: ユーザー。承認済み（2026-12-07）。

## ADR-009: 上位2タイプを診断コードとして表示
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: 既存のプロジェクト方針では、1位と2位を組み合わせた2文字コードを結果の中心に置く。
- 検討した選択肢: 上位1タイプ / 上位2タイプ / 上位3タイプ。
- 採用した判断: 上位2タイプを採用。3位は診断コードに含めない。1位キャラクターを主役、2位を補助的な視覚表現とする。
- 採用理由: 過去の検討との整合性、および結果を簡潔な2文字コードで共有できるため。
- トレードオフ: 3位の興味情報は主コードに反映されない。スコア一覧では6タイプすべてを表示する。
- 影響文書: 01, 03, 04, 07, 10, 13

## ADR更新ルール
判断が承認されたらステータスを「承認」に変更し、決定日・決定者を記録する。却下・廃止時も記録を消さない。新しい判断は既存ADRを黙って書き換えず、新ADRまたは改訂履歴を残す。

## ADR-010: 同点時の上位2タイプ抽出
- ステータス: 承認（ユーザー決定・2026-12-07）
- 背景: 診断コードは必ず上位2タイプの2文字とし、同点が発生しても再現可能なコードを生成する必要がある。
- 検討した選択肢: 同率候補をすべて表示 / 固定順序でタイブレーク。
- 採用した判断: 丸め前のスコア降順で並べ、同点は`R → I → A → S → E → C`の固定順でタイブレークする。結果には同点であることを表示する。
- 採用理由: 2文字コード・30通りの順序付き組合せを維持でき、実装とテストが決定的になる。
- トレードオフ: 固定順序はタイブレークの便宜上の規則であり、理論的・心理学的な優劣を示さない。
- 影響文書: 01, 03, 04, 07, 10, 13


## ADR-012: GitHub feature-branch pushとPR経由main mergeの自律化
- ステータス: 承認
- 決定日: 2026-12-07
- 判断者: ユーザー
- 背景: 日中自律開発を進めるため、ローカルコミットの後にGitHubへ成果を反映し、mainへ統合する運用が必要。
- 検討した選択肢:
  1. ローカルコミットのみ（従来案）
  2. feature branch push + Pull Request + 必須CI通過後のsquash merge
  3. mainへの直接push
- 採用した判断: 2を採用。`autonomous/*`ブランチのみpushし、PR経由でmainへsquash mergeする。ユーザーがGitHub pushとmain mergeを許可した。
- 採用理由: 自律開発を継続しながら、差分・テスト結果・CI・PR履歴をGitHubに残せる。mainへの直接pushより追跡性と停止条件を維持しやすい。
- トレードオフ: GitHub CLI認証、PR、Actionsの`quality`チェックが必要。CI/保護ルールがない場合はmergeできない。
- ガード: `autonomous/publish-pr.ps1`と`autonomous/merge-approved-pr.ps1`のみでリモート操作する。force push、main直push、`--admin`、直接mergeは禁止。
- 影響を受ける設計書: `CLAUDE.md`, `.claude/settings.json`, `.claude/rules/autonomous-development.md`, `docs/12_implementation_plan.md`, `docs/16_autonomous_development.md`, `autonomous/*`, `.autonomous-dev/*`。


## ADR-011: 自律ランナーのランタイム状態・ローカル設定分離とworktree分類
- ステータス: 承認（2026-12-08 利用者の不具合修正指示「M&U自律開発環境 v0.6.1 不具合修正指示」に基づく）
- 決定日: 2026-12-08
- 背景: 初回起動時にT-000-BLOCK-001が発生。ランナーが更新する`.autonomous-dev/RUN_STATE.md`がGit追跡されており、利用者のローカル設定変更（`autonomous/config.psd1`の`StartAt`/`EndAt`/`MaxRunsPerDay`）と合わせて`git status`がdirtyとなり、T-000がclean前提で停止した。加えて、(a) ランナーが追跡対象の`DAILY_REPORT.md`/`BLOCKERS.md`へ追記する、(b) 停止したrunが残す記録の未コミット変更を次回runが利用者変更と区別できない、(c) `gh api`がdenyされ保護ルールを確認する経路がない、(d) `bootstrap-ci`からT-000ブランチへ遷移する手順が未定義、という構造的欠陥があった。
- 検討した選択肢:
  1. 都度、利用者が手動でcommit/stash/ignoreして再開する（一時回避。再発する）
  2. clean判定から`.autonomous-dev/`全体を除外する（利用者の記録編集まで無視してしまう）
  3. ランタイム生成物をGit管理外へ分離し、作業記録はハッシュ付き所有マニフェストで自律変更と利用者変更を区別する。設定は共通/ローカルに分離する
- 採用した判断: 3。
  - ランタイム（`RUN_STATE.md`, `RUN_COUNTER.json`, `RUNNING.lock`, `STOP`, `RUNNER_EVENTS.md`, `WORKTREE_OWNERSHIP.json`, `logs/*`）は`.gitignore`かつ未追跡。ランナーは作業記録を書かない。
  - `autonomous/config.local.psd1`（Git管理外）がallowlistのキーだけを上書きする。GitHub安全設定は上書き不可。
  - `worktree-status.ps1`が`CLEAN`/`AUTONOMOUS_RECORDS_ONLY`/`USER_CHANGES`に分類し、`USER_CHANGES`は安全停止（stage/commit/stash/破棄しない）。
  - `prepare-task-branch.ps1`が任意のブランチ（`bootstrap-ci`含む）から`origin/main`ベースの`autonomous/<TASK-ID>-<slug>`へ遷移する（既存タスクブランチは再開、削除・上書きなし）。
  - `check-main-protection.ps1`が読み取り専用で保護ルールを検証し、権限不足・APIエラーは`UNVERIFIABLE`。`merge-approved-pr.ps1`は`VERIFIED`以外でmergeしない。必須はPR必須・required `quality`・Force Push禁止（MU-D017）。
- 採用理由: 利用者変更の保護（停止）を維持したまま、ランナー自身の生成物でclean判定が失敗する経路を除去できる。判定は内容ハッシュに基づき、利用者が後から編集した記録は再び保護対象になる。
- トレードオフ: Claude run実行中に利用者が同じ記録ファイルを編集すると自律変更と区別できない（実行中は記録を編集しない運用で対処）。所有マニフェストはPCローカルで、別PCへは引き継がれない（その場合は利用者変更として安全側に停止する）。既存cloneでは本変更のmain反映後に`RUN_STATE.md`が未追跡化される。
- 改訂（2026-12-09、T-014、利用者承認D2）: T-009-BLOCK-001で、runがタスクブランチ準備前にmain上で実装し未コミットのまま終了したため、そのコードが`USER_CHANGES`と判定され約13時間停止した。対策として(1) 所有マニフェストを作業記録以外の全パスへ拡張し、新状態`AUTONOMOUS_CHANGES`として次runのタスクブランチへ持ち越す、(2) main上のEdit/Write等をPreToolUse hookで拒否（`.autonomous-dev/`記録は許可）、(3) run出力をUTF-8で記録、(4) `merge-approved-pr.ps1`はmainが別worktreeで使用中ならローカル切替をせずdetachedで終了、とした。利用者変更（run前から存在、またはrun後に再編集）の保護停止は変更しない。トレードオフ: run実行中に利用者が同じ作業ツリーで編集すると自律変更と区別できないため、実行中は別worktreeで作業する。
- 影響文書: `docs/16_autonomous_development.md` §3, §4, §6, §10, §14.5, §15、`docs/10_test_plan.md` §11、`docs/12_implementation_plan.md`、`docs/WORKFLOW.md`、`CLAUDE.md`、`.autonomous-dev/README.md`、`.autonomous-dev/TASKS.md`（T-000）、`autonomous/*`、`.gitignore`、`.github/workflows/ci.yml`、`scripts/validate_project.py`。

## ADR-013: 質問を「ふだんの自分にあてはまるか」形式へ変更（QBank-0.2）
- ステータス: 承認（2026-12-09 利用者「すべて提案どおりに進めてかまいません」、提案D4）
- 番号: ADR-012はADR-007（GitHub）の重複を振り直したもの（T-016）。
- 背景: 利用者が実際に診断を操作し、QBank-0.1（「〜する」活動への興味を5段階で尋ねる形式）は堅く、心理テスト的で、自分の日常を想像しにくいと判断した。
- 検討した選択肢:
  1. QBank-0.1の文面だけを平易にする（形式は「興味」のまま）
  2. 過去の行動経験（「〜したことがある」）を尋ねる
  3. 日常の場面での気持ちの動き（「〜したくなる」「〜が好きだ」）を尋ね、尺度を「あてはまる」系にする
- 採用した判断: 3。全36問を改訂し、尺度を「とてもあてはまる〜まったくあてはまらない」とする。表示順は6問×6ページで、各ページにR/I/A/S/E/Cが1問ずつ入る。
- 採用理由: 読んだ瞬間に自分の場面を思い出せ、回答が楽になる。経験の有無を尋ねる2は機会・家庭環境の差が回答に出るため避けた。気持ちの動きを尋ねることで、興味の方向を推定する目的を保てる。
- トレードオフ: 「あてはまる」は活動への興味より好み・傾向の自己認識に近く、QBank-0.1と得点の意味が完全には一致しない（両版の得点を比較しない）。標準化・妥当性検証済みの尺度ではない点は変わらない。予備確認と権利確認（LC）は未了。
- 変えないもの: 36問・各タイプ6問・5段階、値1〜5、採点式、タイブレーク、30コード。
- 影響文書: `14`（正本）、`07` §2・§8、`04` §6（sessionStorage v2）、`12`、`15`、`18` §5、`10`、`src/content/questions.ts`、`src/lib/quiz/session.ts`。

### ADR-011 追補（2026-12-10、T-026）
- merge済みPRのタスクブランチは「引退」扱いとし、`prepare-task-branch`は再開しない。1タスクを複数PRに分ける運用（MU-D036）と、squash mergeで元ブランチがmainの祖先にならない性質が組み合わさり、引退ブランチの再開→pushのnon-fast-forward拒否で自律実行が全停止した（T-022-BLOCK-001）。
- 引退ブランチ上の未mergeコミットは新ブランチへcherry-pickで持ち越す。force push・remoteブランチ削除・履歴の書き換えはしない。

### ADR-013 追補（2026-12-10、QBank-0.3）
- LC-001の利用者判断により、Q-R-03とQ-C-04の文面を修正した（QBank-0.3）。質問形式・尺度・6問×6ページ・採点式は本ADRのまま変えない。
- sessionStorageは保存スキーマを変えない（キー`riasec-diagnosis-session-v2`、`schemaVersion` 2のまま）。保存データの`questionBankVersion`が現行版と異なれば復元しない既存仕様により、QBank-0.2で途中まで回答したデータは破棄される。

### ADR-011 追補（2026-12-11、T-034）
- 決定: 自律ランナーは利用者・ツールと作業ツリーを共有しない。Claude runは専用worktree（既定`<プロジェクト>-autonomous`）で行い、利用者の作業ツリーの変更は判定しない。専用worktreeに自律所有でない変更が生じた場合は、変更を保持したまま隔離（`git worktree move`、HEADはdetach）して`origin/main`から作り直し、停止しない。ランナーコードは`origin/main`の`autonomous/`を取り出して実行し、更新時は再起動する。
- 理由: 2026-12-10（所有ハッシュ喪失）と2026-12-11（`next dev`が利用者ツリーへ`AGENTS.md`を生成）の停止は、共有ツリーに生じた変更を「利用者変更」として人手対応まで待つ設計が原因で、個別原因を直しても別の変更で再発する。また利用者ツリーのチェックアウトが古いとランナーが古いコードで動き続けた。
- 安全性: 変更の破棄・stash・commit・reset・force push・`git merge`は引き続き使わない。隔離は可逆（フォルダ移動のみ）。
- 却下: 利用者ツリーの未コミット変更を自動commit・退避して続ける案（利用者の作業を勝手に変更するため）、`.gitignore`へ個別追加する案（未知の生成物で再発するため）。

### ADR-011 追補（2026-12-10、T-030）
- 自律ランナーが17:20以降停止した原因は3つ: (1) run中の持ち越しで更新された所有ハッシュをrun後判定が外し、自分の記録を利用者変更と誤判定、(2) 改行形式の違い（LF/CRLF）で3-way mergeが全行衝突し`--union`がTASKS.mdを丸ごと重複、(3) PR #36がmainと競合し、merge・force push禁止のため回復手段がなかった。
- 決定: ランナーはrun前のmanifestを渡して所有を維持する。3-way mergeは改行を正規化し、自律記録の衝突は純粋な追記同士だけ両方保持する（他は停止）。mainより遅れたタスクブランチは一時worktreeで最新mainへcherry-pickした`-N`ブランチに置き換え、旧PRはcloseする。`git merge`・force push・ブランチ削除は引き続き使わない。
- 却下: ガードスクリプトに「mainをタスクブランチへmergeして通常push」を追加する案（`git merge`禁止ルールに反するため）。

### ADR-011 追補（2026-12-10、T-028）
- 存在する参照がすべて`origin/main`より古い祖先で固有コミットがないタスクブランチは「古いブランチ」とし、再開しない。古いブランチを再開すると古いコードの上で作業が始まり、fast-forwardは`git merge`禁止ルールで実行できないため停止した（T-011-BLOCK-001）。
- ローカル`main`が別worktreeでチェックアウト済みなら更新を省略し、`origin/main`から作成する。真の分岐は従来どおり停止する。
- 自律所有の未コミットファイルが切替先でも変わっている場合は`git merge-file`による3-way mergeで持ち越す。衝突時は何も変えない。stash・reset・`git merge`は使わない。

## ADR-014: Azure Static Web Appsへのデプロイ方式と公開ゲート
- 状態: 承認（2026-12-11 利用者指示「T-013 リリース準備・Azure Static Web Apps・GitHub Actions自動デプロイ環境の整備」）
- 背景: ADR-007でAzure Static Web Apps Free + Static Exportを採用済み。公開リリースゲートが閉じている間も、利用者の判断だけで公開できる仕組みを用意する。
- 選択肢: (1) Azureがリソース作成時に生成するワークフロー（Azure側でビルド）、(2) 既存`ci.yml`にdeployジョブを追加し、qualityのビルド成果物をアップロード、(3) 別ワークフローを`workflow_run`で起動。
- 採用案: (2)。`quality`でテストした`out/`をArtifactで渡し、`skip_app_build: true`・`app_location: site`・`output_location: ""`でアップロード。deployは`needs: quality`、mainのpush/手動実行、`vars.AZURE_SWA_DEPLOY_ENABLED == 'true'`のときだけ実行。リソース作成時のデプロイソースは「その他（Other）」とし、ワークフローを自動生成させない。
- 理由: 二重ビルドがない（テスト済みの成果物をそのまま配置）。必須チェック`quality`の名前と既存の保護ルールを変えない。PRでは動かず、Fork PRにはSecretが渡らない。`workflow_run`より構成が単純で、Artifactの出所がmainの同一実行に限られる。
- トレードオフ: PRのプレビュー環境は使わない。mainのCI実行は途中キャンセルしない（直列化）。Application Insightsの接続文字列はまだ渡さない（T-039）。
- 検証: `scripts/validate_project.py`がゲート条件・重複ワークフロー・`pull_request_target`を検査する。
