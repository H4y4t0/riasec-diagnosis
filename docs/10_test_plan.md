<!--
Project: RIASEC職業興味診断サイト
Version: 0.4.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# 10. テスト計画書

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.4.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 1. 目的
要件・画面・採点・共有カードが一貫して動作することを確認する。採点仕様の承認前に期待値を作り込まず、承認後にテストデータを固定する。

## 2. テスト区分
| 区分 | 対象 | 手段 |
|---|---|---|
| 単体 | 入力検証・採点・順位・結果組立 | Vitest等 |
| コンポーネント | 質問UI・進捗・結果表示 | Testing Library等 |
| 結合 | 質問定義→回答→採点→結果カード | 自動テスト |
| E2E | トップ→診断→結果→保存→再診断 | Playwright |
| 表示 | mobile/tablet/desktop | ブラウザー実機/DevTools |
| アクセシビリティ | キーボード、ラベル、コントラスト等 | 自動検査+手動 |
| セキュリティ/プライバシー | 外部通信、Cookie、ログ、依存 | DevTools/監査 |
| 回帰 | 質問・採点変更時 | 固定fixture |

## 3. 質問バンク検証

- `14_question_bank.md`に36問存在する。
- R/I/A/S/E/C各タイプが6問ずつ存在する。
- Question IDの重複がない。
- 表示順が1〜36で欠番・重複がない。
- 同一タイプの質問が連続しない。
- 6問ごとの各ページにR/I/A/S/E/Cが1問ずつ入り、IDの番号がページ番号と一致する（QBank-0.2、自動: questions.test）。
- `src/content/questions.ts`の版・順序・ID・タイプ・質問文・回答尺度が`docs/14`と一致する（自動: questions.test）。
- 6問×6ページの分割・ページ番号変換・未回答/完了判定、ProgressBar（回答数比例）、ScaleInput（radiogroup・5択・完全ラベル・✓表示）（自動: pages.test, ui.test。T-020）。キーボード完走・未回答表示・ダイアログのフォーカスはPlaywright(e2e/)で確認済み（T-011、Edge）。
- 質問バンク版が異なるsessionStorageの保存データ、旧v1キーを復元しない（自動: session.test）。
- キャラクター素材: 6体の公開用画像が透過RGBA PNG・長辺800px以内で、旧矩形クロップ（旧Aの猫）が残っていない（自動: characterAssets.test、T-021）。造形が基準画像と一致することは目視で確認する。
- T-035: 6体の表示用PNGは800×800の透過RGBAで、切り出しの画素を原寸・共通基準線（y=600）でRGBA完全一致のまま配置し、枠外は透明。原本（基準画像3点・cutout 6点）のSHA-256不変、旧表示用PNGが混入していない（自動: characterAssets.test）。
- T-035: タイプ表示名（名詞）と組み合わせ名の規則、30コードの名称が規則どおり（自動: types.test）。結果ヒーローは1位キャラクター1体だけで2位はモチーフ・凡例で表す（自動: Result.test 30コード、layout.test 30コード、E2E）。モチーフが6体の切り出し範囲と重ならない、カードの縦配置が重ならない（自動: layout.test）。質問回答中の画面にキャラクター画像がない（E2E-001）。
- 質問文の測定対象コードと内容が整合することをレビューする。
- 質問文の語彙が中高生を含む一般利用者に理解できることを確認する。
- 経験・能力・自信を尋ねる表現が混入していない。
- 既存検査の質問文・活動リストを転載/翻訳/言い換えしていないことをコンテンツレビューする。

## 4. 採点テストケース（仕様承認済み）
| ID | 入力条件 | 期待結果 |
|---|---|---|
| T-SCORE-001 | 全質問に最小値 | 全タイプが最小スコア |
| T-SCORE-002 | 全質問に最大値 | 全タイプが最大スコア |
| T-SCORE-003 | 1タイプだけ最大、他タイプ最小 | 対象タイプが最高 |
| T-SCORE-004 | 全タイプ同じ回答パターン | 対称設計なら全タイプ同点 |
| T-SCORE-005 | 1問未回答 | validation error、採点しない |
| T-SCORE-006 | 回答値が範囲外 | validation error |
| T-SCORE-007 | 存在しない質問ID | validation error |
| T-SCORE-008 | 同じ入力を複数回採点 | 完全に同じ結果 |
| T-SCORE-009 | 同点のスコア | 上位2タイプ抽出とU-004で確定する同点規則に一致 |
| T-SCORE-010 | 表示丸め前後 | 順位は丸め前の値で決定 |
| T-SCORE-011 | 質問ID重複 | 定義検証で失敗 |
| T-SCORE-012 | タイプ定義欠落 | 定義検証で失敗 |

- T-038: CIの`quality`でE2E（Playwright同梱Chromium、`PW_CHANNEL=""`）を実行する。`out/`に`index.html`・`404.html`・`staticwebapp.config.json`があること、容量・ファイル数の上限を確認する。`scripts/validate_project.py`がdeployジョブの公開ゲート条件（main・quality成功後・`AZURE_SWA_DEPLOY_ENABLED=='true'`）、`pull_request_target`の不使用、`ci.yml`以外のデプロイワークフローがないことを検査する。Azure上での配信確認は初回デプロイ後（docs/21 §9）。

## 5. E2Eシナリオ
- E2E-001 トップから診断を開始できる。
- E2E-002 質問回答・戻る・回答変更ができる。
- E2E-003 未回答がある場合、結果へ進めない。
- E2E-004 全回答後、6タイプのスコアと上位2タイプの2文字コードが表示される。
- E2E-005 結果カード画像を保存できる。
- E2E-006 Web Share API非対応でも代替導線がある。
- E2E-007 再診断で回答状態が初期化される。
- E2E-008 結果画面を直接開いて状態がない場合、安全に誘導される。
- E2E-009 診断途中に再読み込みしても、同一タブ内でsessionStorageから回答と現在位置が復元される。
- E2E-010 診断完了・再診断開始でsessionStorageの診断ドラフトが削除される。
- E2E-011 全ページ（/、/diagnosis/、/types/、/privacy/、/terms/）のフッターに出典・非公式表示（LC-002）がある（`e2e/quality.spec.ts`。文言の完全一致とM&U非記載は`SiteShell.test.tsx`）。

## 6. UI/レスポンシブ
- 360px幅、390px幅、768px幅、1024px以上を確認。
- 文字拡大200%で情報・操作が失われない。
- 長い日本語・改行・質問文でもレイアウトが崩れない。
- キーボードだけで開始・回答・戻る・完了できる。
- フォーカス位置が見える。
- 色だけで選択状態やエラーを示さない。
- キャラクター画像の代替テキストと表示崩れを確認。

## 7. 共有カード
- 画像の縦横比・文字・タイプカラー・キャラクターが正しい。
- 日本語フォントが欠けず、画像出力に含まれる。
- モバイルSafari/Chrome、デスクトップChrome等で保存を確認。
- 画像生成失敗時に結果画面が利用可能。
- 結果カードに回答明細・個人情報・内部識別子が含まれない。

## 8. アクセス解析検証
- ページビュー・診断開始・診断完了・カード保存のイベントが定義どおり記録される。
- 回答値、質問IDと回答の組、タイプ別スコア、上位2文字コード、自由入力がテレメトリに含まれない。
- Application Insights SDKのCookie/SDKストレージが無効である。アプリ本体の診断途中回答用sessionStorageは承認済み仕様どおりに動作する。localStorageは利用しない。
- 解析SDKが読み込めない場合も診断・結果カード機能が正常に動作する。
- Application Insightsの取込量・日次上限・アラートを確認する。

## 9. プライバシー/セキュリティ検証
- 回答選択・結果表示時に回答データの外部通信が発生しない。
- Cookie/localStorage/診断用sessionStorage/Application Insights SDKストレージの利用状況を区別して確認。
- ネットワーク要求に不要な第三者タグがない。
- コンソール・ログに回答内容を出さない。
- `npm audit`等の結果を確認し、重大脆弱性を放置しない。

## 10. 受入基準
Must要件のテストがすべてPass。採点ロジックは全単体テストPass。主要E2EがPass。重大な表示崩れ・アクセシビリティ阻害・プライバシー漏えいがない。失敗は`docs/records/test_results.md`に記録し、未解決のまま完了扱いにしない。


## 11. 自律ランナー回帰テスト（ADR-011）
- 実行: `pwsh -NoProfile -File autonomous/tests/run-tests.ps1`（CIの`quality`でも実行）。依存パッケージなし。一時Gitリポジトリ（bare origin + clone、`main`ベースライン + `autonomous/bootstrap-ci`の空commit）とテスト用`gh`関数を使い、実リポジトリとGitHubに触れない。
- 静的検査: `python scripts/validate_project.py`がランタイムファイルの`.gitignore`登録と未追跡を検査する。

| ID | 検証内容 | 期待結果 |
|---|---|---|
| AR-1 | 起動直後にRUN_STATE/lock/STOP/RUNNER_EVENTS/所有マニフェストを書き込む | 分類`CLEAN`、`git status --porcelain`が空 |
| AR-1b | 旧cloneでRUN_STATEが追跡されたまま更新される | 利用者変更にせず`RUNTIME`扱い |
| AR-2 | `config.local.psd1`で`StartAt`/`EndAt`/`MaxRunsPerDay`を変更 | 実効値に反映、共通設定は不変、Git dirtyにならない |
| AR-2b | ローカル設定でGitHub安全キー・不正値を指定 | 起動エラー（上書き拒否） |
| AR-3 | 利用者が通常ファイルを編集・追加 | `USER_CHANGES`、ブランチ準備は`STOP_USER_CHANGES`、ブランチ/内容/stash/indexが不変 |
| AR-3b | 所有判定 | run中の変更（記録・コードとも）は自律所有。run前からの利用者編集・run後の再編集・破損マニフェストは`USER_CHANGES` |
| AR-3c | runがmain上に未コミットのコード・記録を残す（T-009-BLOCK-001） | `AUTONOMOUS_CHANGES`、ブランチ準備で`CREATED`し変更を持ち越す（stash・index・内容不変）。その後の利用者編集は`USER_CHANGES` |
| AR-3e | mainが別worktreeでチェックアウト済み | 別worktreeでの使用を検出し、merge後のローカル切替を行わない |
| AR-5c | squash merge済みタスクブランチをmainへrebaseし新コミットを追加 | 引退扱いで新ブランチを`origin/main`から作成し、未mergeコミットだけを再適用。旧ブランチ（ローカル/remote）は不変 |
| AR-5e | mainが別worktreeでチェックアウト済み、origin/mainが先行 | ローカルmain・別worktreeを変えず、origin/mainから作成 |
| AR-5f | 別worktreeで使われていないローカルmainが真に分岐 | `STOP_BASE_DIVERGED`、ブランチ・mainとも不変 |
| AR-5g | タスクブランチ（ローカル・リモート）がorigin/mainの祖先で固有コミット0 | 再開せず新ブランチをorigin/mainから作成。旧ローカル/リモートSHA不変。origin/mainと同位置の新ブランチは次回再開 |
| AR-5h | 古いブランチと同じslug | `-2`付きの名前で作成、旧ブランチ不変 |
| AR-5i | ローカルまたはリモートに固有コミットがあり、origin/mainより遅れている | 古いブランチ扱いにせず、新しい方の参照のコミットを最新origin/mainへ再適用（`-2`）。コミットを失わない。ローカル/リモートが分岐していれば`STOP_BRANCH_DIVERGED`（T-030で更新） |
| AR-5j | 古いブランチ上の自律記録（未コミット）がorigin/main側でも別箇所変更 | 3-wayで両方の変更を保持して新ブランチへ持ち越し、自律所有のまま、退避コピーあり |
| AR-5k | 自律記録以外のファイルが同じ箇所で衝突 | `STOP_SWITCH_FAILED`、ブランチ・ファイル・所有状態とも不変 |
| AR-5l | 自律記録に両側が同じ位置（末尾）へ追記（T-011-BLOCK-001の実例） | 両方の追記を保持（純粋な追記同士のみ）、競合マーカーなし、自律所有のまま |
| AR-5d | merge済みheadの上に続けてコミットし同じslugで呼ぶ | `-2`付きの名前で作成し、merge済みコミットは再適用しない。次回は新ブランチを再開 |
| AR-3d | PreToolUse hook | main上の通常ファイル編集・新規作成はexit 2、`.autonomous-dev/`記録・タスクブランチ・リポジトリ外・不正入力はexit 0 |
| AR-4 | RUN_COUNTERとログの反復更新 | `CLEAN` |
| AR-4b | run中に持ち越しで自律記録のハッシュが更新された（2026-12-10 17:20の実例） | run後も自律所有（`AUTONOMOUS_RECORDS_ONLY`）。その後の利用者編集は`USER_CHANGES` |
| AR-4c | run結果の判定（`Get-RunOutcome`） | DONE→次セッション即開始、STOP_BLOCKED/利用上限→RecheckMinutes待機、WAIT_UNTIL→指定時刻まで、エラー→RetryDelayMinutes後に再試行しMaxConsecutiveErrorsで停止、STOP_NO_TASKS→終了。ランナー本体が構文解析でき`-PreviousOwned`を渡す |
| AR-8a | 利用者ツリーに未追跡`AGENTS.md`・変更あり | 専用worktreeをorigin/mainから作成、利用者ツリー不変、タスクブランチ作成可 |
| AR-8b | 専用worktreeに自律所有でない変更 | 変更を保持したまま隔離（HEAD detach、`QUARANTINE.md`）、新しい専用worktreeで継続、同じタスクブランチを再開可 |
| AR-8c | 専用worktreeに自律所有の未コミット記録 | 隔離せず`READY` |
| AR-8d | 専用worktreeのパスにworktreeでないフォルダ／制御ツリーと同一パス | 移動して作成（削除しない）／拒否 |
| AR-8e | タスクブランチが利用者ツリーでチェックアウト中 | 専用worktreeで`-2`へ再構築、利用者ツリー不変 |
| AR-8f | ランナー本体 | Claudeは専用worktreeで実行、`BLOCKED_USER_CHANGES`待機なし、準備失敗は再試行、`RunnerWorktree`はローカル設定可 |
| AR-8g | ランナーコードの取得 | origin/mainの`autonomous/`を取り出して実行、local設定を複製、利用者ツリー不変、merge後の更新を検出 |
| AR-8h | エンドツーエンド（偽claude/gh、利用者ツリーに`AGENTS.md`） | ランチャー→origin/mainコード→専用worktreeでClaude実行、DONE→次セッション、日次上限でのみ終了 |
| AR-5m | PR作成後にmainが進みタスクブランチが遅れた | 一時worktreeで固有コミットを再適用し`-2`を作成、旧ブランチ（ローカル・remote）不変、次回は`-2`を再開、旧PRは置き換えとしてclose（削除・force pushなし） |
| AR-5n | 再適用で`DAILY_REPORT.md`の末尾追記同士が衝突（PR #36の実例） | 両方の記録を保持、見出し重複・競合マーカーなし |
| AR-5o | 再適用で自律記録以外が衝突 | `STOP_REBUILD_CONFLICT`、ブランチ・HEAD不変、`-2`も一時worktreeも残さない |
| AR-5p | 持ち越す自律記録の作業コピーがLF、HEAD/切替先がCRLF（TASKS.md重複の実例） | ファイル全体が重複しない、両側の変更を反映 |
| AR-5q | 自律記録の同じ既存行を両側が変更 | union重複せず`STOP_SWITCH_FAILED`、ファイル・ブランチ不変 |
| AR-5 | `bootstrap-ci`（PRなし）からT-000 | `origin/main`から`autonomous/T-000-git-baseline`を作成（upstreamなし）、`bootstrap-ci`不変、自律記録を持ち越し、2回目は`RESUMED` |
| AR-5b | originだけに既存タスクブランチ | 追跡ブランチとして再開（重複作成しない） |
| AR-6 | 保護ルールAPIが権限エラー | `UNVERIFIABLE`、merge gateが例外 |
| AR-6b | `merge-approved-pr.ps1`を保護ルール未確認で実行 | PR参照・merge前に失敗終了 |
| AR-6c | `check-main-protection.ps1`の終了コード | 権限エラー=3、検証済み=0 |
| AR-6d | 未設定／不足／Rulesetのみ／Ruleset API失敗 | `NOT_CONFIGURED`／`INCOMPLETE`／`VERIFIED`／`UNVERIFIABLE` |
| AR-6e | 保護ルール未確認時のT-000ブランチ作成 | 作成は可能、`UNVERIFIABLE`とmerge拒否を報告 |
| AR-7 | publish guardのランタイムファイル判定 | 追跡解除（削除）は許可、追加・変更はpush拒否 |
| AR-8 | merge済み判定（gh実出力`state=MERGED`） | `MERGED`/`CLOSED`+mergedAtは成功、未merge・OPEN・nullは失敗 |
| AR-P | `autonomous/**/*.ps1`の構文解析 | エラー0 |
| AR-R | 本リポジトリのランタイムファイル追跡 | 0件 |

- 実機確認（Windows Task Scheduler経由の2回スモークテスト）は利用者PCで別途実施し、結果を`docs/records/test_results.md`に記録する。自動テストのPassを実機スモークテストのPassとして扱わない。

## 12. 要件→設計→実装→テスト対応表（T-016）
| 要件 | 設計 | 実装（src） | テスト |
|---|---|---|---|
| FR-001/011 | 03, 04 | `app/page.tsx`, `app/privacy`, `app/terms` | `Result.test.tsx`（免責表示）、E2EはT-011 |
| FR-002 | 03, 08 | `content/types.ts`, `app/types` | `types.test.ts` |
| FR-003/004/010 | 04 | `components/Quiz.tsx`, `content/questions.ts` | `questions.test.ts`, `session.test.ts` |
| FR-005/006 | 07 | `lib/diagnosis/scoring.ts` | `scoring.test.ts`（T-SCORE系） |
| FR-007 | 07, 17 | `components/Result.tsx`, `content/results.ts` | `results.test.ts`, `Result.test.tsx` |
| FR-008/009 | 13 | `lib/card/layout.ts`, `render.ts` | `layout.test.ts`, `characterAssets.test.ts` |
| FR-012 / NFR-005 | 02, 04 | `lib/quiz/session.ts`, `lib/analytics/appinsights.ts` | `privacy.test.ts`, `session.test.ts`, `events.test.ts` |
| NFR-010 | 02 | `components/Analytics.tsx`, `lib/analytics` | `events.test.ts` |
| 自律ランナー（ADR-011/012） | 16 | `autonomous/*` | `autonomous/tests/run-tests.ps1` |

### 12.1 テストID（T-017）
| ID | 内容 | ファイル |
|---|---|---|
| T-SCORE-001〜012 | 採点の境界・同点・エラー・純粋性（§4） | `scoring.test.ts` |
| T-SCORE-013 | 固定fixtureによる採点回帰（手計算の期待値） | `scoring.test.ts` |
| T-RESULT-001 | 30コード全ての5項目が非空 | `results.test.ts` |
| T-RESULT-002 | `docs/17`の5項目（名称・紹介・興味の傾向・活動例・問い）との完全一致 | `results.test.ts` |
| T-RESULT-004 | 組み合わせ別新項目（R/I 10コード）のdocs/17完全一致・件数・断定表現なし | `results.test.ts` |
| T-RESULT-003 | 30コードすべてでResultが結果文・2文字コードを描画 | `Result.test.tsx` |
| T-RESULT-004 | タイプ別6本（特徴3・価値観3・強み・ストレス）が非空で`docs/17` §2Aと一致、断定表現なし | `results.test.ts` |
| T-QBANK-001 | ID形式`Q-{type}-NN`・type妥当性、6問ページ構成、`docs/14`の順序・本文・尺度同期 | `questions.test.ts`（個別ケースとして実装済み） |
| T-DS-001 | タイプ色inkが白・紙色に対し4.5:1以上、カード色が`types.ts`と一致、基本トークンのコントラスト | `ui/ui.test.tsx` |
| T-DS-002 | Button/Card/Sticker/TypeBadgeの描画とタイプ色変数（T-019） | `ui/ui.test.tsx` |
| VAL-LC | 完了扱いのLCに確認者・確認日・証跡が記録されていること | `scripts/validate_project.py` |

テストIDの個別登録はT-017で実施した（上表）。E2E（Playwright 18件: `npm run test:e2e`）・axeコントラスト/ARIAはT-011で実施済み（結果は`docs/records/test_results.md`）。Firefox/Safari・実機・200%拡大・カード画像目視・CI組込は未実施で、Passとしない。
