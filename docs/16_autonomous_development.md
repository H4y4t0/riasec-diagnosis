<!-- Project: RIASEC診断 / Version: 0.6.2-draft / Updated: 2026-12-08 -->
# 16. Claude Code日中自律開発・運用設計

- プロジェクト: RIASEC診断（法人設立予定名称: M&U）
- 文書バージョン: 0.6.2-draft
- 更新日: 2026-12-08
- 状態: 運用設計案。Windows PCへのタスク登録は利用者が実施する

## 1. 目的

既存のシステム開発で使っている自律運用パターンをM&Uに適用する。Claude Codeが、日中にTASKSを読み、1タスク単位で調査・設計・実装・テスト・レビュー・ローカルコミットを連続実行し、進捗と判断を`.autonomous-dev/`へ残す。利用者は原則として毎朝、進捗・成果・問題点を確認する。

この仕組みはClaude Codeを無制限に動かすものではない。PCの稼働、ネットワーク、Claudeの利用上限、モデル可用性、停止スイッチ、作業時間帯に従う。専用のGitHubリポジトリのローカルcloneで運用し、個人ファイルや別プロジェクトを同じ作業フォルダーに置かない。

## 2. 参照する既存運用パターン

既存システム開発で使われている次の方式をM&U向けに適用する。
- `.autonomous-dev/`でPROGRESS・TASKS・BLOCKERS・DECISIONS・DAILY_REPORTを管理する。
- Claude Codeが次の作業を選択し、通常の設計・実装・テスト判断で利用者の逐一承認を待たない。
- `TASKS.md`の優先順位・依存関係から次の未完了作業を選ぶ。
- 1タスク/1 Claude Codeプロセスを基本とし、タスク間で会話コンテキストをリセットする。
- `WAIT_UNTIL`、`STOP_BLOCKED`、`STOP_NO_TASKS`等の状態を明示し、一定間隔で再確認する。
- STOPファイルと二重起動防止ロックを設ける。
- GitHubへのfeature branch pushと、PR経由のmain squash mergeはユーザー許可済み。main直接push・force push・公開デプロイは自動化しない。

## 3. 実行環境・時間

| 項目 | 初期設定 | 変更方法 |
|---|---|---|
| OS | Windows 10/11 | 利用PCで確認 |
| 開発環境 | VS Code | 既存環境を利用 |
| 実行シェル | PowerShell 7 (`pwsh`) | — |
| 設定ファイル | 共通: `autonomous/config.psd1`（Git管理）／PC固有: `autonomous/config.local.psd1`（Git管理外） | §15.2 |
| Claude | Claude Code CLI（Pro OAuthログイン） | CLIの更新・再ログイン |
| 実行時間 | 毎日 09:00〜18:00（PCのローカル時刻/JSTを想定） | `config.local.psd1`の`StartAt` / `EndAt` |
| 再起動契機 | 09:00、30分ごとの再実行、Windowsログオン時 | タスクスケジューラ |
| 同時実行 | 1プロセスのみ | 排他ロック + Task Scheduler IgnoreNew |
| 1実行の上限 | 30 agentic turns | `MaxTurnsPerRun` |
| 1日あたりの実行回数上限 | 100回（カウンタを`RUN_COUNTER.json`に保持） | `config.local.psd1`の`MaxRunsPerDay` |
| 通常エラー | 5分後に再試行、3回連続でそのランナーを終了 | config |
| 利用上限/ブロッカー | 最大60分間隔で再確認 | config |

土日も設定時間内なら動作する。曜日を限定する場合はタスクトリガーの変更が必要。

PCがシャットダウン中は実行できない。スリープ中はTask SchedulerのWakeToRunで起動を試みるが、電源設定・ファームウェア・端末状態に依存する。Windowsへログインし、ネットワーク接続とClaude認証が利用可能な状態を維持する。

## 4. 実行方式

1. Windows Task Schedulerが09:00に起動する。
2. 以後09:00から17:30まで30分ごと、およびユーザーログオン時に起動を試みる。すでにランナーが動作中ならTask Schedulerの`IgnoreNew`で重複起動しない。
3. `autonomous/autonomous-dev.ps1`がSTOPファイル・ロック・時間・認証・設定（共通＋ローカル）を確認し、Claude起動前にworktreeを分類する（§15.3）。利用者変更があればrunを消費せず待機する。
4. Claude Codeを非対話CLI（`claude -p`）で1タスクだけ実行する。CLIセッション履歴は`--no-session-persistence`で保存せず、進捗・判断・再開情報は`.autonomous-dev/`の状態ファイルに残す。
5. Claude CodeはCLAUDE.md、docs、TASKS、BLOCKERS、PROGRESSを読み、最優先の実行可能な作業を1つ選ぶ。
6. 調査/実装/テスト/レビュー/文書更新を行い、作業記録とDAILY_REPORTを更新する。
7. テストが通った場合は`autonomous/<TASK-ID>-<slug>`ブランチにローカルコミットする。
8. `autonomous/publish-pr.ps1`を通して当該ブランチだけをoriginへpushし、base=`main`のPRを作成/更新する。
9. GitHubの必須`quality`チェックがpassし、PRが非Draft・MERGEABLEで、head SHAが検証後に変わっていない場合だけ`autonomous/merge-approved-pr.ps1`を通してsquash mergeする。`--admin`や直接mergeは使わない。
10. merge確認後にローカルmainを`git pull --ff-only`で更新し、タスクをDONEにする。PRチェックがpending/failedの場合はマージせず、同じPRを維持して再確認・修正する。
11. 状態マーカーを出力し、ランナーが次の動作を決める。
12. DONEなら次の新規CLIセッションを開始する。STOP_NO_TASKSなら終了し、次の30分スケジュールまたはログオン時に再確認する。日次実行回数は`RUN_COUNTER.json`で永続化する。

Claude Codeの非対話実行は`claude -p`、権限モードは`--permission-mode auto`、プロンプト承認は`--permission-prompts none`、ターン上限は`--max-turns`を使う。初回セットアップ時に`setup-check.ps1`がPowerShell 7、Claude Code CLIの最低バージョン（v2.1.268）、Claude.aiサブスクリプションOAuth認証、`ANTHROPIC_API_KEY`の不在、Gitのclean状態を確認する。CLIのオプション対応は最低バージョンで担保し、古い場合は`claude update`で更新する。

## 5. 自律判断の範囲

### 5.1 Claude Codeに委任する判断
- 次のタスク選択、タスク分割、通常の実装方式・命名・関数分割
- テスト追加、失敗原因の調査、修正、再テスト
- 設計書の整合修正、ADR記録（既承認要件の範囲内）
- レビュー指摘の重要度判定と修正
- ローカル開発ブランチの作成・切替・コミット
- `autonomous/*`ブランチのGitHubへのpushと、GitHub PRの作成/更新
- 必須`quality`チェック通過済みPRの`main`へのsquash merge（専用ガードスクリプト経由のみ）
- 未解決作業があればBLOCKERSへ記録し、独立した次タスクへ進む判断

### 5.2 利用者の操作・判断を必要とする境界
以下は自律実行しない。理由と必要な作業をBLOCKERSに残し、他の独立作業を進める。
- Azureリソース作成、課金プラン変更、予算・課金上限の変更
- DNS・独自ドメイン・証明書・本番設定変更
- 本番デプロイ・公開・公開停止
- 商標出願、法人設立、法的見解の確定、第三者への許諾申請
- 画像生成サービス・フォント・素材等の契約/購入/有料プラン加入
- 秘密情報・認証情報の取得、出力、外部送信
- 利用者データの収集範囲拡大、診断回答・結果のサーバー送信
- 既存の承認済み要件を変えるプロダクト判断

## 6. 安全制約
- `--dangerously-skip-permissions`、`bypassPermissions`、広範な自動許可を使用しない。
- `auto`モードと最小限の許可ルールを使用し、危険な操作がブロックされた場合は回避せずBLOCKERSに記録する。
- `.env*`、認証トークン、秘密鍵、接続文字列を読み取り・表示・ログ・コミットしない。
- GitHubへのpushは`autonomous/publish-pr.ps1`だけで行い、`autonomous/*`以外のブランチを拒否する。mainへの直接push、force push、remote branch deleteは禁止。
- mainへのmergeは`autonomous/merge-approved-pr.ps1`だけで行う。PRはbase=`main`、head=`autonomous/*`、非Draft、MERGEABLEを要求し、必須`quality`チェックがすべてpassでなければmergeしない。
- mergeコマンドに`--admin`、`--auto`、`--delete-branch`を使用しない。GitHubの保護ルールがmergeを拒否した場合は回避せずBLOCKERSに記録する。
- 直接の`git push`、`git merge`、`gh pr create`、`gh pr merge`、`gh api`はBash/PowerShellの設定でdenyし、ガードスクリプトのみ許可する。PowerShellツールは`CLAUDE_CODE_USE_POWERSHELL_TOOL=1`で有効化する。
- ローカルコミットはテスト・差分レビュー・`git diff --check`後に限る。
- 本番公開・Azure変更・外部契約をしない。
- 診断回答・スコア・2文字結果コードをApplication Insightsやログに送らない。
- 既存の利用者変更・未コミット作業を確認せずに上書きしない。
- 作業前に`autonomous/worktree-status.ps1`で変更を分類する。`USER_CHANGES`ならstage/commit/stash/破棄/上書きせず`STOP_BLOCKED`とする（§15.3）。
- タスクブランチへの遷移は`autonomous/prepare-task-branch.ps1`だけで行う（§15.4）。ブランチの削除・reset・強制更新はしない。
- ランナーは追跡対象の作業記録（PROGRESS/TASKS/BLOCKERS/DECISIONS/DAILY_REPORT）を書かない。ランナー事象はGit管理外の`RUNNER_EVENTS.md`へ記録する。

## 7. 状態マーカー

Claude Codeの最終出力の末尾には、次のうち1つを必ず出力する。

| マーカー | 意味 | ランナーの動作 |
|---|---|---|
| `AUTONOMOUS_STATUS: DONE` | 1タスク完了、記録済み | 新しいセッションで次タスクへ |
| `AUTONOMOUS_STATUS: WAIT_UNTIL=2026-12-08T09:00:00+09:00` | 時刻/利用枠等による待機 | 最大60分単位で再確認 |
| `AUTONOMOUS_STATUS: STOP_BLOCKED` | 人手/外部依存のため実行可能タスクなし | 60分後に再確認 |
| `AUTONOMOUS_STATUS: STOP_NO_TASKS` | 実行可能タスクなし | 現在のランナーを終了。次のスケジュールで再確認 |

`STOP`ファイルが作成された場合は、実行中の1タスク終了後に新しいタスクを開始せず終了する。通常停止は`autonomous\stop.ps1`を使う。実行中のCLIを直ちに中断する緊急時のみ`autonomous\emergency-stop.ps1`を使う（Task Schedulerの実行中タスクを停止するため、編集中ファイルが不完全になる可能性がある。再開前に`git status`と差分を確認する）。手動フォアグラウンド起動中ならCtrl+Cでも停止できる。

## 8. 再試行・停止条件
- Claude CLIの通常エラー: 5分待って再試行。3回連続で失敗したらそのランナーを終了。
- 利用上限/レート制限: エラーメッセージを記録し、最大60分間隔で再確認。使用制限を回避しない。
- 認証失敗: 自動再ログインを試みない。BLOCKERSに記録し終了。
- 3回連続で状態マーカーが出ない: 出力を記録して終了。
- `STOP`ファイル: 現在の1タスク終了後に終了。
- 18:00到達: 新しいタスクを開始せず終了。
- 日次実行回数上限到達: 終了し翌日のスケジュールに委ねる。
- 二重起動: 既存プロセスがロックを保持していれば後発プロセスは終了。

## 9. 日々確認する場所

毎朝、利用者は次を確認する。
1. `.autonomous-dev/PROGRESS.md` — 全体進捗と次の予定
2. `.autonomous-dev/DAILY_REPORT.md` — 前日/直近の作業・テスト・コミット
3. `.autonomous-dev/BLOCKERS.md` — 人手作業・外部回答・権利確認待ち
4. `.autonomous-dev/TASKS.md` — 残タスクと優先順位
5. `.autonomous-dev/DECISIONS.md` — Claude Codeが行った判断
6. `.autonomous-dev/logs/` — CLIの詳細出力（ローカルのみ、Git管理外）

## 10. セットアップ・操作

事前準備として、GitHubリポジトリを作成してこのプロジェクト一式を配置し、初期ベースラインをmainへ手動でcommit/pushしておく。以降、自律ランナーは`autonomous/*`ブランチをpushし、PR経由でmainへsquash mergeしてよい。初期ベースラインの作成・初回main pushはセットアップ時の一度だけ利用者が行う。

プロジェクトルートでPowerShell 7を起動し、初回のみ以下を実行する。

```powershell
# 1. Claude Code CLIのバージョンを確認・必要なら更新
claude --version
claude update  # v2.1.268未満の場合

# 2. Claude.aiサブスクリプションでログイン（未ログインの場合）
claude auth login
claude auth status

# 3. プロジェクトルートで一度対話起動し、workspace trustを確認して終了
claude
# trust確認後、Claude Code内で /exit

# 4. PC固有設定（任意。Git管理外）
Copy-Item .\autonomous\config.local.example.psd1 .\autonomous\config.local.psd1
#    StartAt / EndAt / MaxRunsPerDay 等を編集（config.psd1は編集しない）

# 5. 事前確認（PowerShell 7。worktree分類・main保護ルールも検査）
.\autonomous\setup-check.ps1

# 6. スケジュール登録（ユーザー権限。管理者権限は原則不要）
.\autonomous\install-scheduled-task.ps1

# 7. 今すぐ開始
.\autonomous\start.ps1

# 状態確認
.\autonomous\status.ps1

# 停止（現在のタスク終了後に止める）
.\autonomous\stop.ps1

# 緊急停止（実行中のタスクを中断する。通常は使わない）
.\autonomous\emergency-stop.ps1

# 再開
.\autonomous\start.ps1

# スケジュール解除
.\autonomous\remove-scheduled-task.ps1
```

初回起動前に、GitHubリポジトリを作成し、プロジェクト一式をmainへ初期commit/pushしたうえで、そのリポジトリをcloneする。初回のmain baseline pushは利用者が行う。次にGitHub CLIを`gh auth login`で認証し、mainのbranch protectionでPR必須・required check `quality`・force push禁止・branch deletion禁止を設定する。人間のレビュー必須は、日中自律mergeを止めるため、必要と判断した場合を除き設定しない。さらにプロジェクトルートで一度`claude`を対話起動し、workspace trustを確認して終了する。未コミット変更がないclean状態にしておく。T-000はGitHubリポジトリ・認証・main・clean状態を確認する。以降の`autonomous/*` branch pushとPR経由main mergeは、ガードスクリプトで自律実行する。

Task Schedulerの実行時間上限は24時間に設定し、ログオン時刻が早くてもランナー側の09:00〜18:00判定を妨げないようにする。実際の自律開発時間はランナー側で制御する。

スクリプトは初期雛形であり、Windows PC上でのPowerShell構文確認・Task Scheduler登録・2タスクのスモークテスト前に本番運用済みとは扱わない。初回は`autonomous/config.local.psd1`（Git管理外）で`MaxRunsPerDay = 2`等を設定し、テスト用タスク2件だけで挙動を確認してから値を戻す。`autonomous/config.psd1`（共通設定）は編集しない。編集するとworktreeがdirtyになり、T-000が利用者変更として停止する。

## 11. 利用上限・課金
- Claude Proの利用枠はClaudeアプリ/Claude Code間で共有される。日中の連続実行が常に可能とは限らない。
- Pro OAuthで利用する。`ANTHROPIC_API_KEY`環境変数が存在する場合は起動を止める。`claude auth status`のJSONで`authMethod`が`claude.ai`または`oauth_token`の場合のみ続行し、API key等の従量課金経路では続行しない。
- 通常作業はSonnetを基本とし、難しい横断的設計・デバッグに限って上位モデルを使う。
- 利用上限に達したら待機・停止し、別アカウントやAPIキーへ自動切替して回避しない。

## 12. 非保証事項
- PCの電源断・ネットワーク切断・Windows更新・Claude側の障害・利用上限中は作業が止まる。
- タスクスケジューラのWakeToRunはスリープ復帰を試みるが、電源断中の実行はできない。
- 自動レビューは独立した人間レビューと同等ではない。公開前には利用者が差分と権利ゲートを確認する。


## 13. GitHub push・main mergeの許可範囲（ユーザー決定）

2026-12-07、利用者は日中自律開発に対してGitHubへのpushおよびmainへのマージを許可した。これは次の制約付きで実行する。

| 操作 | 許可 | 条件 |
|---|---|---|
| `autonomous/*`へのpush | 許可 | `autonomous/publish-pr.ps1`のみ。clean worktree、秘密ファイルなし、originがGitHubであること |
| PR作成/更新 | 許可 | base=`main`、head=`autonomous/*`。同一ブランチのOpen PRは重複作成しない |
| PR経由squash merge | 許可 | `autonomous/merge-approved-pr.ps1`のみ。必須`quality`チェックpass、PR非Draft・MERGEABLE、head SHA再確認 |
| mainへの直接push | 禁止 | 初回の初期ベースラインpushは利用者のセットアップ作業 |
| force push / remote branch delete | 禁止 | いかなる理由でも実行しない |
| `gh pr merge --admin` | 禁止 | ブランチ保護・レビュー条件を回避しない |
| 本番デプロイ / Azure変更 | 禁止 | 別途利用者が実施 |

### mainブランチに設定するGitHubルール
- `main`への変更はPull Request経由にする。
- Required status checksにGitHub Actionsの`quality`を登録する。
- Force pushesとbranch deletionを禁止する。管理者も保護ルールを回避できない設定（Branch protectionのInclude administrators、またはRulesetのDo not allow bypassing）を有効にする。
- 人間による必須レビューは自動マージを止めるため、利用者が別途必要と判断しない限り要求しない。
- branch protectionがmergeを拒否した場合、Claude Codeは`--admin`で回避せずBLOCKERSへ記録する。

### PRの標準手順
1. `main`を`git pull --ff-only origin main`で最新化する。
2. `autonomous/<TASK-ID>-<slug>`ブランチで1タスクを実施する。
3. lint/typecheck/test/build、`git diff --check`、差分レビュー、設計書更新を完了する。
4. ローカルコミットする。
5. `pwsh -NoProfile -File autonomous/publish-pr.ps1 -Title ... -Body ...`を実行する。
6. `pwsh -NoProfile -File autonomous/merge-approved-pr.ps1 -PullRequestNumber <number>`を実行する。
7. merge確認後、ローカルmainがcleanであることを確認して次タスクへ進む。

### mergeを許可しない条件
- 必須`quality` checkが存在しない、pending、failure、cancel、skippingのいずれか。
- PRのbase/headが規定外、Draft、conflict/mergeable unknown。
- CI確認後にhead SHAが変化。
- worktreeがcleanでない。
- GitHubがレビュー・branch protection等を理由にmergeを拒否。
- 秘密情報・未許諾素材・権利ゲート未解決の公開素材が含まれる場合は、PRは作成できても公開ゲートを解除しない。権利関連ファイルは設計/調査記録としての変更か、公開用素材の追加かを区別する。


## 14. GitHub初期設定（自律push・main mergeを有効にする前提）

### 14.1 GitHub側で利用者が一度設定する項目
1. 専用GitHubリポジトリを作成し、`main`をdefault branchにする。
2. 初期ベースラインを`main`へ一度だけ手動pushし、そのリポジトリをPCへcloneする。
3. GitHub CLIで`gh auth login`を実施する。認証情報やトークンはファイルに保存・転記しない。
4. `main`にbranch protection ruleまたはrulesetを設定する。
5. `main`への直接pushを禁止し、Pull Request経由の変更を必須にする。
6. Required status checkにGitHub Actionsの`quality`を指定する。
7. Force pushとbranch deletionを禁止する。管理者も保護ルールを回避できないようにする。
8. 日中自律mergeを成立させるため、人間による必須Approveは既定では要求しない。必要なら自律mergeはブロックされる。

### 14.2 GitHubプランの制約
GitHub公式の現行案内では、protected branches / rulesetsはpublic repositoryではGitHub Freeでも利用できるが、private repositoryではGitHub Pro・Team・Enterpriseが必要。private repositoryを公開化する判断や有料プランへの変更はClaude Codeが行わない。private + Freeで保護ルールを設定できない場合、PRのCIチェックが通っていてもガードスクリプトはmain mergeを拒否する。利用者がプランまたは公開範囲を判断するまで、feature branch pushとPR作成までに留める。

### 14.3 マージ条件
- GitHub側の`main`保護ルールが有効である。
- `quality`がrequired status checkとして登録されている。
- PRのrequired checksがすべてpassであり、`quality`が含まれる。
- PRが`main`宛て、`autonomous/*`発、非Draft、MERGEABLE。
- CI確認後にPR head SHAが変わっていない。
- GitHubがmergeを拒否した場合は`--admin`等で回避しない。

### 14.4 自動化の境界
| 操作 | 自動化 |
|---|---|
| `autonomous/*`へのpush | 許可（`publish-pr.ps1`のみ） |
| PR作成・既存PRの再利用 | 許可（`publish-pr.ps1`のみ） |
| 必須CI pass後のmain squash merge | 許可（`merge-approved-pr.ps1`のみ） |
| mainへの直接push | 禁止 |
| force push / remote branch deletion | 禁止 |
| `--admin`による保護回避 | 禁止 |
| Azure本番デプロイ・課金変更 | 禁止 |

### 14.5 main保護ルールの確認（必須3項目・GitHub画面での確認手順）

自律mergeの前提となる**必須設定**は次の3つ（2026-12-08 利用者指示、MU-D017）。

| 必須設定 | ブランチ保護（classic）での名称 | Ruleset での名称 |
|---|---|---|
| PR必須 | Require a pull request before merging | Require a pull request before merging |
| required status check `quality` | Require status checks to pass before merging → `quality` を追加 | Require status checks to pass → `quality` を追加 |
| Force Push禁止 | Allow force pushes を**オフ** | Block force pushes を**オン** |

推奨（未設定でも警告のみ）: branch deletion禁止（Allow deletionsオフ／Restrict deletionsオン）、管理者を含める（Do not allow bypassing the above settings／Rulesetのbypass listを空にする）。必須Approve数は0のままにする（1以上にすると自律mergeは止まる）。

**自動確認**: `pwsh -NoProfile -File autonomous/check-main-protection.ps1`（読み取り専用のGETのみ）。classic保護とRulesetの両方を読み、どちらかで必須3項目が満たされれば`MAIN_PROTECTION=VERIFIED`（exit 0）。不足は`INCOMPLETE`／`NOT_CONFIGURED`（exit 2）。権限不足・APIエラーは成功扱いにせず`UNVERIFIABLE`（exit 3）。`merge-approved-pr.ps1`は`VERIFIED`以外ではmergeしない。`setup-check.ps1`と`prepare-task-branch.ps1`も結果を表示する。Claude Codeの対話/自律セッションは`gh api`を直接実行できない（denyルール）。確認はこのスクリプトを通す。

**利用者がGitHub画面で確認する手順**（APIで確認できない場合）:
1. ブラウザでリポジトリを開き、**Settings** → 左メニュー **Code and automation** → **Branches** を開く。
2. **Branch protection rules** に `main` のルールがあれば **Edit** を開き、次を確認する。
   - ☑ Require a pull request before merging（Required approvals は 0）
   - ☑ Require status checks to pass before merging、検索欄で `quality` を選び一覧に表示されている（一度でも`quality`ジョブが実行済みでないと候補に出ない）
   - ☐ Allow force pushes（オフ）
   - 推奨: ☐ Allow deletions（オフ）、☑ Do not allow bypassing the above settings
3. Rulesetを使う場合は **Settings** → **Rules** → **Rulesets** で、Target branchesに `main`（またはDefault）を含み **Enforcement status: Active** のRulesetを開き、次を確認する。
   - ☑ Require a pull request before merging
   - ☑ Require status checks to pass → `quality`
   - ☑ Block force pushes
   - 推奨: ☑ Restrict deletions、**Bypass list** が空
4. 確認後、`.\autonomous\check-main-protection.ps1`（または`setup-check.ps1`）を利用者のターミナルで実行し、`MAIN_PROTECTION=VERIFIED`を確認する。画面で確認した結果は`.autonomous-dev/BLOCKERS.md`のGH-SETUP-001に日時と確認者を追記する。画面確認だけではガードスクリプトのmerge条件は満たされない（APIで`VERIFIED`となる必要がある）。



## 15. ランタイム状態・ローカル設定・worktree判定（v0.6.2、ADR-011）

T-000-BLOCK-001（2026-12-08初回起動時）では、ランナーが更新する`RUN_STATE.md`がGit追跡されており、利用者のローカル設定変更（`config.psd1`）と合わせてworktreeがdirtyと判定され、T-000が停止した。さらに、停止したrunが記録した`BLOCKERS.md`の未コミット変更が次回runで利用者変更と区別できない構造だった。以下で構造的に再発を防ぐ。

### 15.1 ファイルの区分

| 区分 | ファイル | Git | 書き込み主体 | clean判定 |
|---|---|---|---|---|
| ランタイム | `.autonomous-dev/RUN_STATE.md`, `RUN_COUNTER.json`, `RUNNING.lock`, `STOP`, `RUNNER_EVENTS.md`, `WORKTREE_OWNERSHIP.json`, `logs/*`（`logs/README.md`除く） | 管理外（`.gitignore`・未追跡） | ランナー・制御スクリプト | 対象外 |
| PC固有設定 | `autonomous/config.local.psd1` | 管理外 | 利用者 | 対象外 |
| 共通設定 | `autonomous/config.psd1`, `config.local.example.psd1` | 管理 | PR経由 | 対象（変更は利用者変更） |
| 作業記録 | `.autonomous-dev/PROGRESS.md`, `TASKS.md`, `BLOCKERS.md`, `DECISIONS.md`, `DAILY_REPORT.md`, `reviews/*` | 管理 | Claude Codeセッション | 所有判定（§15.3） |
| その他 | コード・docs等 | 管理 | タスク | 対象 |

ランナーは作業記録を書かない。CLI未検出・認証・利用上限・STOP等のランナー事象は`RUNNER_EVENTS.md`（ローカル）に記録し、`status.ps1`で表示する。`publish-pr.ps1`はランタイムファイルを追加・変更するcommitのpushを拒否する（旧版で追跡されていたランタイムファイルの追跡解除＝削除は許可）。`scripts/validate_project.py`（CIの`quality`）はランタイムファイルが`.gitignore`に列挙され、追跡されていないことを検査する。

### 15.2 共通設定とローカル設定

- `autonomous/config.psd1`: 共通の既定値（Git管理）。利用者は編集しない。
- `autonomous/config.local.psd1`: PC固有の上書き（Git管理外）。`config.local.example.psd1`をコピーして作成する。
- 全スクリプトは`autonomous/lib/AutonomousCommon.ps1`の`Get-AutonomousConfig`で「共通→ローカル」の順に読み、ローカル値を優先する。
- ローカルで上書きできるキーは`StartAt`, `EndAt`, `ScheduleIntervalMinutes`, `MaxTurnsPerRun`, `MaxRunsPerDay`, `Model`, `RetryDelayMinutes`, `MaxConsecutiveErrors`, `RecheckMinutes`, `LogRetentionDays`に限定する。`GitHubBaseBranch`, `GitHubBranchPrefix`, `GitHubRequiredCheck`等の安全設定は上書き不可（指定するとエラーで起動停止）。
- 値検証: `StartAt`/`EndAt`は`HH:mm`かつ`EndAt > StartAt`、回数・分は正の整数。

### 15.3 worktree分類（`autonomous/worktree-status.ps1`）

`git status --porcelain -z --untracked-files=all`の各パスを次に分類する。

| 結果 | 条件 | 動作 |
|---|---|---|
| `CLEAN` | 変更なし（ランタイムはignoreされ表示されない） | 続行 |
| `AUTONOMOUS_RECORDS_ONLY` | 作業記録の未コミット変更で、`WORKTREE_OWNERSHIP.json`のハッシュと一致 | 続行。タスクブランチへ持ち越し、タスクと一緒にcommitしてよい |
| `AUTONOMOUS_CHANGES` | 作業記録以外（コード・docs・素材）の未コミット変更で、`WORKTREE_OWNERSHIP.json`のハッシュと一致（中断したrunが残した作業） | 続行。破棄せず、その作業が属するIN_PROGRESSタスクのブランチへ持ち越し（`CARRIED_CHANGE`）、レビュー・テスト後にcommitする（T-014） |
| `USER_CHANGES` | 上記以外の変更が1つでもある | 安全停止。stage/commit/stash/破棄/上書きをしない（exit 2） |

所有判定: ランナーはClaude run直前に変更パスとSHA-256を記録し、run直後に`WORKTREE_OWNERSHIP.json`を更新する。ランタイム以外の全パスのうち「run前はclean（またはrun前から自律所有かつ未編集）で、run中に変更されたもの」だけを自律所有とする（2026-12-09 T-014で作業記録以外にも拡張。T-009-BLOCK-001でrunが残したコードを利用者変更と判定し半日停止したため）。run前から利用者が編集していたファイル、run後に利用者が再編集したファイル（ハッシュ不一致）は自律所有にしない。マニフェストが壊れている場合は「所有なし」として扱う（判定を緩めない）。制約: Claude run実行中に利用者が同じファイルを編集した場合は区別できないため、実行中（`RUNNING.lock`存在中）はランナーの作業ツリーを編集しない（利用者・対話セッションは別worktreeで作業する）。

main上の編集防止: `.claude/settings.json`のPreToolUse hook（`autonomous/hooks/guard-base-branch-edit.ps1`）が、現在ブランチがbase branch（main）の作業ツリーにあるファイルへのEdit/Write/MultiEdit/NotebookEditを拒否する（`.autonomous-dev/`の作業記録は許可）。ブランチ準備前の実装を防ぎ、所有マニフェストは取りこぼし時の回復手段とする。run出力はUTF-8で読み取りログへ保存する。

run中に`prepare-task-branch`が持ち越し・3-way mergeした自律所有ファイルはハッシュがmanifest上で更新される。ランナーはrun前のmanifestを保持して`Update-WorktreeOwnership -PreviousOwned`へ渡し、run前に自律所有だったファイル、またはmanifestの現ハッシュと一致するファイルを自律所有のまま残す（2026-12-10 T-030。以前はrun後の判定で更新後ハッシュとrun前スナップショットを比べて所有を外し、自分の記録を利用者変更と誤判定して17:20以降停止した）。

ランナーはClaude起動前に**ランナー専用worktree**（§15.6）を分類する。利用者の作業ツリーの変更は判定対象外で、停止理由にならない。専用worktreeに自律所有でない変更がある場合も待機せず、§15.6の隔離（quarantine）で継続する（T-034。2026-12-10以前は`USER_CHANGES`で`BLOCKED_USER_CHANGES`待機し、人手対応まで停止した）。

### 15.4 タスクブランチへの遷移（`autonomous/prepare-task-branch.ps1 -TaskId T-000 -Slug git-baseline`）

1. worktreeを分類し、`USER_CHANGES`なら何も変更せず`PREPARE=STOP_USER_CHANGES`（exit 2）。`AUTONOMOUS_RECORDS_ONLY`/`AUTONOMOUS_CHANGES`は未コミットのまま新ブランチへ持ち越す（`CARRIED_RECORD`/`CARRIED_CHANGE`。stash・破棄しない）。
2. `git fetch origin`し、`origin/main`（初期ベースライン）が存在しなければ`STOP_NO_BASELINE`。
3. 同じTask IDの`autonomous/<TASK-ID>-*`ブランチを探す。PRがmerge済みのブランチ（`gh pr list --head <branch> --state merged`）は「引退」扱いとし、再開・変更・削除しない。残りが1本ならそれへ切り替えて再開（`RESUMED`）、複数なら`STOP_AMBIGUOUS_TASK_BRANCH`。
4. なければローカル`main`をfast-forwardのみで更新し（不可なら`STOP_BASE_DIVERGED`、書き換えない）、`origin/main`から`--no-track`で`autonomous/<TASK-ID>-<slug>`を作成（`CREATED`）。名前が引退ブランチと同じなら`-2`、`-3`…を付ける。upstreamをmainにしないため、誤ってmainへpushする経路を作らない。
   現在ブランチが引退ブランチで、mainにもmerge済みPRのheadにも含まれないコミットがあれば、新ブランチへ順にcherry-pickする（`CARRIED_COMMIT`）。競合したら中止して元のブランチへ戻し`STOP_CARRY_CONFLICT`（何も書き換え・削除しない）。
   存在する参照（ローカル・origin）がすべて`origin/main`より厳密に古い祖先で固有コミットがないブランチは「古いブランチ」とし、再開しない（変更・削除もしない）。`origin/main`と同じ位置のブランチ（作成直後で未コミット）は再開する。ローカルかリモートのどちらかに固有コミットがあれば従来どおり再開する（T-028）。
   ローカル`main`が別worktree（ランナーの作業ツリー等）でチェックアウト済みなら、ローカル`main`は更新せずに`origin/main`から作成する（gitが別worktreeのブランチ更新を拒否するため。T-028）。
   持ち越す自律所有ファイルが`HEAD`と切替先の両方で変わっていて`git switch`が拒否した場合は、`git merge-file`で3-way merge（base=HEAD、ours=作業コピー、theirs=切替先）する。3-way mergeは改行をLFへ正規化して行い、結果は作業コピーの改行形式で書く（T-030。作業コピーLF・HEAD/切替先CRLFのとき全行衝突→`--union`でTASKS.md全体が重複した）。自律記録（`.autonomous-dev/*.md`等）は、衝突箇所が「両側とも純粋な追記（base側が空）」の場合だけ両方の追記を残す。既存行を両側が変更した衝突、自律記録以外のファイルの衝突は持ち越さない。すべて衝突なしのときだけ、作業コピーを`.autonomous-dev/logs/carry-*/`へ退避し、切替後にmerge結果を書き、所有manifestのハッシュを更新する（`MERGED_CARRIED`）。衝突時は何も変えずに`STOP_SWITCH_FAILED`。
   再開対象のブランチ（ローカル・originの新しい方。両者が分岐していれば`STOP_BRANCH_DIVERGED`）が`origin/main`を含まない場合（PR作成後に他タスクがmergeされた等）は再開しない。`publish-pr.ps1`は最新`origin/main`を含むブランチしか受け付けず、`git merge`・force pushは禁止のため、そのままでは止まる（2026-12-10 T-011-BLOCK-003、PR #36が`DAILY_REPORT.md`で競合）。代わりに一時worktreeで最新`origin/main`へブランチ固有のコミット（パッチ同等のものを除く）をcherry-pickし、`<branch>-2`（使用済みなら`-3`…）を作って切り替える（`CREATED`、`SUPERSEDES=<旧ブランチ>`）。衝突は自律記録の純粋な追記同士だけ両方保持で解消し、それ以外は`STOP_REBUILD_CONFLICT`（何も変更しない）。旧ブランチはローカル・remoteとも変更・削除せず、`git config branch.<旧>.muSupersededBy`で引退扱いにする。`publish-pr.ps1`は新PRを作成・更新したとき旧ブランチの開いたPRを「置き換え」コメント付きでcloseする（削除・force pushはしない）。T-030（T-011はこの処理で`-2`へ再構築しPR #38でmerge）。
5. main保護ルール（§14.5）と最新のmain CI（`quality`、mainへのpushでも実行）を表示する。保護ルールが`VERIFIED`でなくてもブランチ作成・push・PR作成は可能だが、mergeは拒否される。

現在ブランチが`autonomous/bootstrap-ci`等であること自体は停止理由にしない。既存ブランチ・利用者の変更は削除・上書きしない（`bootstrap-ci`はそのまま残る）。

1タスクを複数PRに分けてよい（例: T-022、MU-D036）。2本目以降も同じTask IDで`prepare-task-branch.ps1`を呼べば、merge済みの1本目は引退扱いになり新しいブランチが作られる。2026-12-09以前は手順3がPRの状態を確認せず、squash merge済みブランチを再開→ローカルでmainへrebase→pushがnon-fast-forwardで拒否され、以後の全実行が`STOP_BLOCKED`になった（T-022-BLOCK-001、T-026で修正）。GitHubに到達できずmerge状態が分からない場合は従来どおり再開する。

### 15.6 ランナー専用worktreeとランナーコードの取得（T-034）

停止の再発（2026-12-10: 所有ハッシュ喪失、2026-12-11: 利用者の作業ツリーで`next dev`が`AGENTS.md`を自動生成）の共通原因は、ランナーが利用者・ツールと同じ作業ツリーを使い、そこに生じた自分以外の変更で停止する設計だった。恒久対策として次の構成にする。

| 項目 | 内容 |
|---|---|
| 制御ツリー | Task Schedulerが起動する作業ツリー（例: `C:/work/riasec-diagnosis`）。利用者が自由に使う。ランタイム状態（RUN_STATE・RUNNER_EVENTS・RUN_COUNTER・RUNNING.lock・STOP・logs）はここに置き、`status.ps1`/`stop.ps1`/`start.ps1`は従来どおり |
| ランナー専用worktree | 既定は兄弟フォルダ`<プロジェクトフォルダ名>-autonomous`（例: `C:/work/riasec-diagnosis-autonomous`）。`RunnerWorktree`（`config.local.psd1`で上書き可）で変更できる。Claude runのカレントディレクトリ、worktree分類、所有manifest、`prepare-task-branch`・`publish-pr`・`merge-approved-pr`はすべてここで動く。**利用者はこのフォルダを編集しない** |
| 作成 | 各run前に`Initialize-RunnerWorktree`が確認し、無ければ`origin/main`から`git worktree add --detach`で作る。`package-lock.json`が変わったら`npm ci`を実行する（失敗は記録のみ） |
| 隔離（quarantine） | 専用worktreeに自律所有でない変更があれば、HEADをdetachしてから`git worktree move`で`<path>-quarantine-<日時>`へ移し（変更はそのまま保持、`QUARANTINE.md`に理由）、`origin/main`から作り直して継続する。破棄・stash・commit・resetはしない。ファイルロック等で移動できなければ、その場に残して`<path>-<日時>`を新たに作る。隔離したworktreeは`status.ps1`に表示され、Claudeのpromptにも渡してDAILY_REPORTへ記録させる。確認後の削除は利用者が行う |
| 準備失敗 | git fetch不可等で専用worktreeを用意できない場合は停止せず`RetryDelayMinutes`後に再試行する |
| 別worktreeのブランチ | 再開候補のタスクブランチが利用者の作業ツリーでチェックアウト中なら、切替できないため§15.4の再構築（`-N`）と同じ方法で続ける |
| ランナーコード | Task Schedulerが起動したスクリプトはランチャーとして動き、`origin/main`の`autonomous/`を`git archive`で`.autonomous-dev/logs/runner-bin/<tree>/`（Git管理外）へ取り出して実行する（`config.local.psd1`も複製）。利用者の作業ツリーがどのブランチでも、merge済みの最新コードで動く。実行中に`origin/main`の`autonomous/`が変わったら終了コード75で抜け、ランチャーが新しいコードで即時再起動する。取り出しに失敗した場合は手元のコードで動く |

人手が必要なのは、認証の失効（手動ログイン）とSTOPの解除だけである。利用者の作業ツリーの未コミット変更・ブランチ状態は、ランナーの停止理由にならない。

### 15.5 回帰テスト

`pwsh -NoProfile -File autonomous/tests/run-tests.ps1`（依存なし。一時Gitリポジトリとテスト用`gh`関数を使用し、実リポジトリ・GitHubに触れない）。CIの`quality`でも実行する。テスト項目は`docs/10_test_plan.md` §11。
