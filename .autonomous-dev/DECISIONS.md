# DECISIONS

| ID | 日付 | 判断 | 根拠 | 影響 |
|---|---|---|---|---|
| MU-D001 | 2026-12-07 | 36問、各タイプ6問 | ユーザー承認 | 質問バンク/採点/テスト |
| MU-D002 | 2026-12-07 | 5段階回答、タイプ別平均を0〜100点へ正規化 | ユーザー承認 | 診断ロジック/結果 |
| MU-D003 | 2026-12-07 | 上位2タイプを2文字コードで表示。同点時は丸め前得点、固定順R>I>A>S>E>Cでタイブレークし、同点表示を付ける | ユーザー承認 | 診断ロジック/30結果 |
| MU-D004 | 2026-12-07 | Next.js Static Export + TypeScript | ユーザー承認 | アーキテクチャ/CI |
| MU-D005 | 2026-12-07 | Azure Static Web Apps Freeを公開候補として採用 | ユーザー承認。契約・リソース作成は別途手動 | デプロイ設計 |
| MU-D006 | 2026-12-07 | Application InsightsをCookieなし・固定イベント方式で採用 | ユーザー承認 | 解析/プライバシー |
| MU-D007 | 2026-12-07 | 回答をサーバーに送信しない | ユーザー承認 | DB/API/解析 |
| MU-D008 | 2026-12-07 | 診断途中の回答をsessionStorageで一時保存 | ユーザー承認 | 診断UI/プライバシー |
| MU-D009 | 2026-12-07 | 共有カードは1080×1350px | ユーザー承認 | 結果カード |
| MU-D010 | 2026-12-07 | サービス名は「RIASEC診断」、M&Uは法人設立予定名称 | ユーザー承認 | 表記/ブランド |
| MU-D011 | 2026-12-07 | キャラクター素材はタイプごとに個別管理し、既存造形を維持 | ユーザー承認 | 素材管理 |
| MU-D012 | 2026-12-07 | 日中の自律開発は09:00〜18:00 JSTを初期値とする | 運用設計案。利用者がconfigで変更可能 | ランナー |
| MU-D013 | 2026-12-07 | v0.5初期案：ローカルコミットのみ許可し、push/main merge/deployは禁止 | 既存運用を初期移植した時点の案。2026-12-07のMU-D014でGitHub操作の範囲を変更 | Git運用（廃止・履歴） |
| MU-D014 | 2026-12-07 | `autonomous/*`へのGitHub push、PR作成/更新、required `quality`通過後のPR経由main squash mergeを自律実行可とする | ユーザーが明示的に許可。ガードスクリプトとGitHub branch protectionを必須化 | Git運用・自律ランナー |

## MU-D014の実行境界（2026-12-07）
- 許可: `autonomous/*`ブランチのpush、PR作成/更新、required `quality` check通過後のPR経由`main` squash merge。
- 実行経路: `autonomous/publish-pr.ps1`と`autonomous/merge-approved-pr.ps1`のみ。
- 禁止継続: `main`直接push、force push、直接git merge、`gh pr merge --admin`、remote branch deletion、Azureデプロイ・Azureリソース作成・課金変更。
- PRのrequired checkやbranch protectionが不明・未設定・失敗の場合はmergeしない。

## 自律判断の追記
Claude Codeはこの表を削除しない。新たな判断は`MU-D014`以降に追加し、承認済み要件変更と実装上の判断を明確に分ける。


## 2026-12-07 GH-001: GitHub push・main PR mergeの許可
- 判断者: ユーザー
- 決定: 日中自律開発でGitHubへのpushとmainへのマージを許可する。
- 実行方式: `autonomous/*` feature branch push → base `main`のPR → required `quality` check pass後にsquash merge。
- 制約: main直push、force push、remote branch deletion、`--admin`による保護回避、直接mergeは禁止。ガードスクリプト経由のみ。
- 初回作業: GitHubリポジトリ作成・初期baselineのmain push・GitHub CLI認証・branch protection設定はセットアップ時に利用者が行う。
- 影響: ADR-012、docs/16、CLAUDE.md、`.claude/settings.json`、自律ランナー、setup-check。

## 2026-12-08 T-000A: T-000-BLOCK-001の構造的再発防止（ADR-011）

| ID | 日付 | 判断 | 根拠 | 影響 |
|---|---|---|---|---|
| MU-D015 | 2026-12-08 | ランタイム状態（RUN_STATE/RUN_COUNTER/RUNNING.lock/STOP/RUNNER_EVENTS/WORKTREE_OWNERSHIP/logs）をGit管理外・未追跡とし、ランナーは作業記録（PROGRESS/TASKS/BLOCKERS/DECISIONS/DAILY_REPORT）を書かない。ランナー事象は`RUNNER_EVENTS.md`へ | 利用者の不具合修正指示§1・§3。ランナー自身の生成物でclean判定が失敗しないため | ランナー、status、.gitignore、validate_project |
| MU-D016 | 2026-12-08 | 設定を共通`config.psd1`（Git）とPC固有`config.local.psd1`（Git管理外）に分離。ローカル上書きは運用キーのallowlistに限定し、GitHub安全設定は上書き不可 | 指示§2。ローカル設定でpush/merge条件を弱められないようにするため | 全autonomousスクリプト |
| MU-D017 | 2026-12-08 | main保護ルールの必須項目をPR必須・required `quality`・Force Push禁止の3つとし、branch deletion禁止・管理者バイパス禁止は推奨（警告）とする。確認は読み取り専用の`check-main-protection.ps1`で行い、権限不足・APIエラーは`UNVERIFIABLE`（成功扱いにしない）。`merge-approved-pr.ps1`は`VERIFIED`以外でmergeしない | 指示§5で必須設定が3項目と明示された。T-000受入条件・docs/16 §14.5を更新 | merge、T-000、setup-check |
| MU-D018 | 2026-12-08 | worktreeを`CLEAN`/`AUTONOMOUS_RECORDS_ONLY`/`USER_CHANGES`に分類。作業記録はrun前後のSHA-256比較で自律所有を判定し、run前からの利用者編集・run後の再編集・記録以外のファイルは利用者変更として安全停止する | 指示§3「単純に無視せず利用者変更とランタイム生成物を区別」。パスだけでは利用者の記録編集を区別できないため | ランナー、worktree-status、prepare-task-branch |
| MU-D019 | 2026-12-08 | タスクブランチ遷移を`prepare-task-branch.ps1`に一本化。任意ブランチから`origin/main`ベースで`--no-track`作成、既存タスクブランチは再開、mainはfast-forwardのみ、ブランチ削除・reset・stashなし | 指示§4。`bootstrap-ci`にいることを停止理由にしない | T-000以降の全タスク |
| MU-D020 | 2026-12-08 | CIの`quality`でランナー回帰テストを実行し、mainへのpush時にもCIを実行する。追跡されていた`scripts/__pycache__/*.pyc`（生成物）を追跡解除し`__pycache__/`をignore | 指示§6・§1（実行時生成物の方針統一）。main CI状態をT-000で確認可能にするため | ci.yml、FILE_INDEX |
| MU-D021 | 2026-12-08 | `merge-approved-pr.ps1`のmerge確認は`state=MERGED`（または`CLOSED`かつ`mergedAt`あり）を成功とし、最大約15秒再確認する。T-000Bとして別PRで修正 | PR #1で、GitHub上はmerge済みなのにスクリプトが`CLOSED`を要求して失敗終了した実績（`gh pr view`の実出力: state=MERGED） | merge、全タスクの完了処理 |
| MU-D022 | 2026-12-08 | T-002では質問文を変更せず、36問の評価と修正案のみ`reviews/T-002_qbank_quality_review.md`へ記録する。採用はユーザーレビュー後にQBank-0.2として行う | docs/14 §8がユーザーレビュー後の変更をQBank-0.2と定める。質問文は権利・内容の公開前ゲート対象で、自律判断で確定しない | T-006, T-007, 質問バンク |
| MU-D023 | 2026-12-08 | 結果コンテンツ30コードを`docs/17_result_content.md`に新規起草し、見出し名称は固定の性格ラベルでなく表示用見出しと位置づける。`validate_project.py`で30コード網羅・必須項目・断定表現を機械検査する | docs/07 §6が組合せラベルの根拠・誤解リスクのレビューを要求。T-003受入条件（30コード網羅、1位/2位の区別、断定回避） | T-008, 結果画面実装 |

| MU-D024 | 2026-12-08 | T-004でNext.js 16 + React 19 + Vitest + ESLint flat configを採用。Node 22を`.nvmrc`/CIで固定、`output:'export'`・`trailingSlash:true`・`images.unoptimized`。プレースホルダーは`noindex`で公開ゲートを閉じたまま | ADR-002/U-005の範囲内。Azure SWAでの静的配信とローカル検証の再現性 | `package.json`、`next.config.ts`、CI |

| MU-D025 | 2026-12-08 | 診断UIはクライアントコンポーネントとし、hydration差異回避のため`useSyncExternalStore`でブラウザー確定後に本体を描画、復元は本体の初期化時に1回だけ行う。保存はStorage注入の純粋モジュールに分離し、不正データは破棄して新規開始。完了時・やり直し時に削除。結果計算が未実装の間は完了画面を暫定表示 | docs/04 §6、docs/14 §6。lint(`react-hooks/set-state-in-effect`)に適合しつつ復元を実現。追加依存なし | Quiz、T-007/T-008の結果接続 |

| MU-D026 | 2026-12-08 | 採点は`src/lib/diagnosis/scoring.ts`に集約。順位は整数合計で比較（全タイプ6問のため合計順=スコア順）し、表示用スコアのみ式で算出。同点フラグはタイプごと（`tied`）と上位2タイプ（`tieInTopTwo`）で保持。不正入力は例外でなくResult型。`algorithmVersion`は`ALG-0.1` | docs/07 §4–5、docs/04 §3–7。浮動小数点誤差で丸め前順位が変わらないことを保証 | T-008、テスト |

| MU-D027 | 2026-12-08 | 結果は`/diagnosis`の完了状態としてメモリー上で表示し、`/result`ルートは作らない。結果文は`docs/17`を正本とし`src/content/results.ts`へ機械変換、一致をテストで検査。キャラクター画像は権利ゲート未解消のため使わず名称のみ表示 | 結果の保存・URL共有はMVP範囲外（docs/03 §2）で、`/result`直アクセス時は状態がなくトップへ戻すだけになるため。CLAUDE.md §4/§8 | T-009、docs/03 SCR-005 |

| MU-D028 | 2026-12-08 | Application Insights SDK(`@microsoft/applicationinsights-web` 3.4.6, 完全固定)を、`NEXT_PUBLIC_APPINSIGHTS_CONNECTION_STRING`設定時のみ動的importする。Cookie/SDKストレージ/Ajax・Fetch・例外自動収集を無効化。イベントは`diagnosis_start`/`diagnosis_complete`/`card_save`のプロパティなし固定のみ、ページビューはパス部分のみ。開始は新規セッションの最初の回答時、完了は採点成功時。`card_save`はT-009で接続 | ADR-008/NFR-005。未設定時は読込・通信なしで診断が動作。接続文字列は環境変数でGit外に置く | `src/lib/analytics/`、`Analytics.tsx`、Quiz |

| MU-D029 | 2026-12-08 | 個別素材は基準画像の矩形クロップのみで作成（背景透過化・リサイズ・色補正なし）。カードはCanvasで直接描画し1位キャラ+コード+6スコア、2位は帯の補助色で表現。`sharp`は`next`の推移的依存を素材生成スクリプトでのみ利用し、package.jsonに追加しない。`card_save`はPNG生成成功時のみ送信 | docs/08 §6・13、CLAUDE.md §4（造形不変）、依存最小化 | `scripts/crop_characters.mjs`、Result、T-011 |

| MU-D030 | 2026-12-09 | T-014: 自律所有を作業記録以外へ拡張（`AUTONOMOUS_CHANGES`）、main上の編集をhookで拒否、runログUTF-8化。理由: T-009-BLOCK-001で自律作業が利用者変更と判定され約13時間停止。利用者変更の保護停止は不変 | 利用者承認D2（2026-12-09）。ADR-011改訂 |

| MU-D031 | 2026-12-09 | T-015: `trackPageView`は`pageViewPayload`経由で`refUri:""`を渡しリファラーを送らない。プライバシーページを実装状態（Application Insights導入済み・接続設定時のみ動作）に更新し、SDK付与のブラウザー情報・IP由来の地域、タブ複製時のsessionStorage複製を注記 | SRC-002、NFR-005。回答・得点・コードを送らない設計は不変 | `appinsights.ts`、privacy、T-011 |

| MU-D032 | 2026-12-09 | QBank-0.2: 質問を「ふだんの自分にあてはまるか」形式へ全面改訂、尺度を「あてはまる」系へ変更、6問×6ページ順。sessionStorage v2で版不一致を破棄。ADR番号は012をT-016の振り直し用に空けADR-013とした | 利用者承認D4（2026-12-09）。ADR-013 |

| MU-D033 | 2026-12-09 | T-021: 6体を透過PNG化。白背景の基準画像は「淡い無彩色以外」を境界とする塗りつぶしで背景を抜き、本体とつながらない効果線は除去。Aは利用者提供の四足の猫画像（元から透過）から輪郭線色を境界として影・効果線を除去し、元のアルファを保持。造形・色・輪郭は変更なし。旧矩形クロップと生成スクリプトは削除（旧Aの残存防止） | 利用者承認D7（2026-12-09）。docs/18 §8 |

- 2026-12-09 T-016: ADR-007（GitHub）をADR-012へ振り直し、新U-ID（U-018問い合わせ窓口、U-019ドメイン）を採番。仕様は変更しない。

| MU-D034 | 2026-12-09 | T-019: タイプ色の正本を`types.ts`（base/ink/tint）に置き、CSSは`--type-*`変数をインラインで受ける。フォントはnext/font/googleでビルド時取り込み（日本語は全スライス、`preload:false`）。ui部品はT-019ではButton/Card/Sticker/TypeBadgeのみ、他はT-020/T-023で実装 | docs/18 §3 |

| MU-D035 | 2026-12-09 | T-020: フックを使うui部品（ScaleInput/Dialog）はサーバーコンポーネントから読まれる`ui/index.tsx`と分け`ui/client.tsx`（use client）に置く。ScaleInputはネイティブradio＋数字キー1〜5、DialogはネイティブをshowModal。回答時の次質問スクロールは`prefers-reduced-motion`時に行わない | docs/18 §5 |

| MU-D036 | 2026-12-09 | T-022: docs/18 §6.2の分割許容に従い、第1弾はタイプ部（§2A、見出しは`##### <型>`で既存の`#### <コード>`検査と衝突させない）のみ。組み合わせ部は後続PRで改訂するまでContentDraft-0.1を維持 | docs/18 §6 |
| MU-D037 | 2026-12-09 | T-022第2弾: 新項目は既存5項目の直後に追記し旧テスト・検査を維持。`COMBO_CONTENT`は未完コードを含まない部分マップとし、全30コード充足は第4弾で検査へ切替。問い2問は既存の問いを流用 | docs/18 §6 |

| MU-D038 | 2026-12-10 | T-026: merge済みPRのタスクブランチは再開せず引退扱い。未mergeコミットは新ブランチ（同名なら`-2`等）へcherry-pickで持ち越す。GitHubに到達できない場合は従来どおり再開（安全側: pushで止まる） | T-022-BLOCK-001の再発防止。ADR-011追補 |

| MU-D039 | 2026-12-10 | T-027: LC-001を利用者判断済みとしてCLOSED。Q-R-03・Q-C-04を利用者採用の修正案へ変更しQ-R-02は維持（QBank-0.3）。質問文の変更のみのため保存スキーマ・キーは変えない（版不一致は既存仕様で破棄）。画像の権利ゲート表記をLC-001→LC-006へ訂正 | 利用者判断（2026-12-10）。`.autonomous-dev/reviews/rights/LC-001_question_similarity.md` |

| MU-D040 | 2026-12-10 | T-023: 結果の長文ブロックは「続きを読む」にネイティブ`<details>`を使い、SSR/テストで全文が検査でき、キーボード操作が標準で成立するようにした。名称・問いは旧`RESULT_CONTENT`を継続利用 | docs/18 §6.1 |

| MU-D041 | 2026-12-10 | T-024: OGPは`sharp`（既存の推移的依存、devスクリプトのみ）で`scripts/make_ogp.mjs`が生成する静的PNG1枚。カードの縦配置は純粋関数`computeCardLayout`にして下端余白をテスト可能にした。X/LINE共有は`window.location.origin`のトップURLと固定文のみ（結果コード・スコアは含めない） | docs/18 §7 |

| MU-D042 | 2026-12-10 | T-028: タスクブランチの全参照がorigin/mainより古い祖先（固有コミット0）なら古いブランチとして再開しない（origin/mainと同位置は再開）。mainが別worktreeでチェックアウト済みならローカルmain更新を省略。自律所有の未コミットファイルは`git merge-file`の3-way mergeで持ち越し、衝突時は何も変えず停止。古いブランチは削除・変更しない | T-011-BLOCK-001の再発防止。ADR-011追補 |

| MU-D043 | 2026-12-10 | T-011: E2EはPlaywright（devのみ）で、端末のMicrosoft Edge（channel=msedge）を使いブラウザーDLを避ける。a11yは既存の推移的依存axe-coreを直接注入し追加依存を増やさない。`out/`を自前の静的サーバーで配信。CI組込は導入方針未決のため見送り（`PW_CHANNEL`で変更可） | 依存最小化（CLAUDE.md §6） |

| MU-D043 | 2026-12-10 | T-030: run前の所有manifestをrun後判定へ渡す。3-way mergeは改行を正規化し、自律記録は純粋な追記同士の衝突だけ両方保持。mainより遅れたタスクブランチは一時worktreeで最新mainへcherry-pickした`-N`ブランチに置き換え、旧PRはclose（merge・force push・ブランチ削除なし）。run結果判定を純粋関数`Get-RunOutcome`へ分離 | RUNNER-STALL-20261210、T-011-BLOCK-003。ADR-011追補 |

| MU-D044 | 2026-12-10 | T-031: 出典・非公式表示は全ページ共通フッター（`SiteShell`）に1か所の定数`THEORY_NOTICE`として表示。利用者指定の文言を改変せず、運営者名・M&Uは付けない。LC-002を利用者判断済みとしてCLOSED | 利用者指示（2026-12-10）。`reviews/rights/LC-002_theory_attribution.md` |

| MU-D045 | 2026-12-10 | T-032: LC-003を利用者判断済みとしてCLOSED。有償・非公開のVRT・SDS資料の購入・全文照合は不要（利用者判断）。36問・結果説明30件の独自作成は利用者の申告として記録し、未比較範囲・非保証を残す | 利用者指示（2026-12-10）。`reviews/rights/LC-003_content_derivation.md` |

| MU-D046 | 2026-12-10 | T-033: 新しいAの基準画像は6体シート（透過）のため、従来どおりA枠だけを切り出す。透過済み画像では本体に接する半透明の縁（アルファ<200、最大3px）を元のまま残し、輪郭線のアンチエイリアスを変えない。床の影・離れた効果線は他5体と同様に除く。他5体は`ONLY=A`で再生成対象外とし、SHA-256をテストで固定 | 利用者指示（2026-12-10） |

| MU-D047 | 2026-12-11 | T-034: ランナーは専用worktreeで動き、利用者ツリーの変更を判定しない。専用worktreeの想定外の変更は隔離（移動のみ、破棄なし）して継続。ランナーコードはorigin/mainから取り出して実行し、更新時は終了コード75で再起動。Next.jsが生成する`AGENTS.md`はNext.jsの推奨どおりコミットする | RUNNER-STALL-20261211。ADR-011追補 |

| MU-D048 | 2026-12-11 | T-035: キャラクター表示用PNGの800×800化は、拡大による画質劣化と造形変更を避けるため原寸1:1配置とした（6体は同じ基準画像の同じ縮尺のため、原寸で視覚的な大きさが揃う）。足元をy=600に揃え、透明余白の追加（extend）だけで作る。2位のモチーフは独自の線画アイコン（各タイプ3種）で、結果画面とカードは共通の構図データ（heroArt.ts）を使う。組み合わせ名は利用者指定の規則「{2位の添え方}の{1位の表示名}」を30コード一律に適用し、旧名称（ひと言と内容が重複）は置き換えた。理論名（現実的など）は`TYPE_DEFINITIONS.japanese`に残し、表示名と分ける。 | 利用者指示（2026-12-11）、docs/17 §2.1、docs/18 §6.3・§8 |

| MU-D049 | 2026-12-11 | T-036: LC-004はOPENのまま。WIPOの画像検索で、M&Uのロゴと同じ「M」「U」のモノグラムで日本でも登録済みの図形商標「MU」（第35類、称呼エムユウ）を確認したため、「重大な懸念なし」と判断できない。M&U維持方針（利用者決定）は変更せず、専門家確認事項として記録。J-PlatPatは停止中で未実施と明記し、実施済みと扱わない。LC-005・LC-007は連動して閉じない。 | `.autonomous-dev/reviews/rights/LC-004_m_u_name_and_logo_clearance.md` |

| MU-D050 | 2026-12-11 | T-037: LC-004〜LC-007を利用者の明示的な判断でCLOSED。LC-004・LC-005は先行商標の存在と役務の近接性等の未確認事項を記録したうえでの残存リスク受容、LC-006・LC-007はChatGPT生成物（利用者申告）としてOpenAI利用条件を記録したうえでの商用利用判断。いずれも専門家の法的クリアランス・非侵害保証ではないと各記録に明記。B-003は設立時の商号調査が残るためOPEN維持。公開ゲートはLC-008等が残るため閉じたまま。 | 利用者指示（2026-12-11）、`.autonomous-dev/reviews/rights/LC-004〜LC-007` |

| MU-D051 | 2026-12-11 | T-038: 利用者指示の推奨ファイル名docs/16〜18は既存文書（自律開発・結果文面・全面改善）と重複するため、docs/19（開発環境）・20（Azure構築）・21（運用）とした。デプロイは既存`ci.yml`にゲート付きdeployジョブを追加（ADR-014）。T-013は完了条件にAzure作成・公開判断を含むためBLOCKEDのままとし、リポジトリ側の作業をT-038として完了、Application Insights配線をT-039（利用者判断待ち）に分離。CSPヘッダーはAzure上の検証が必要なため未設定とし、公開前チェックに記載。 | 利用者指示（2026-12-11）、ADR-014 |
