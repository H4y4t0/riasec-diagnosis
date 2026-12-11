<!--
Project: RIASEC診断
Version: 0.1.0
Updated: 2026-12-11
Status: 構築・初回デプロイ手順（T-038）。リポジトリ側の設定は実装・検証済み。Azure側の操作は利用者が実施する（B-005）。
-->
# 20. Azure Static Web Apps 構築・デプロイ手順書

- サービス名: RIASEC診断
- 文書バージョン: 0.1.0
- 更新日: 2026-12-11
- 関連: ADR-007（Azure Static Web Apps Free）、ADR-008（Application Insights）、ADR-014（デプロイ方式）、`docs/21_deployment_operations.md`（運用・復旧）
- 状態: **リポジトリ側は完了。Azureリソース未作成（B-005 OPEN）。公開リリースゲートはCLOSED**。本書の手順を実施しても、§7の「デプロイ有効化」は公開判断（B-004・B-006・LC-008）が済むまで行わない。

## 0. 全体の流れと利用者の作業
| 順 | 作業 | 実施者 | 完了条件 | 本書 |
|---|---|---|---|---|
| 1 | Azure Portalへのログインとディレクトリ確認 | 利用者 | Azure Portalの「サブスクリプション」に1件以上表示される | §2 |
| 2 | サブスクリプションの確認または準備 | 利用者 | 状態が「有効」のサブスクリプションがある | §2.4 |
| 3 | Static Web Apps（Free）の作成 | 利用者 | リソースの概要ページにURL（`https://<名前>.azurestaticapps.net`）が表示される | §3 |
| 4 | デプロイトークンの取得 | 利用者 | トークンをクリップボードにコピーした（どこにも保存しない） | §4 |
| 5 | GitHub Secretへの登録 | 利用者 | Secretsの一覧に`AZURE_STATIC_WEB_APPS_API_TOKEN`が表示される | §5 |
| 6 | 初回デプロイ（公開判断後） | 利用者が変数を設定 → GitHub Actionsが実行 | Actionsの`deploy`ジョブが成功し、URLでサイトが表示される | §7 |

1〜5は公開前に実施してよい（Freeプランは無料。手順1〜5だけではサイトは公開されない）。6はサイトの公開そのものなので、公開判断の後に実施する。

## 1. リポジトリ側の構成（実装済み・2026-12-11）
| 項目 | 値 | 根拠 |
|---|---|---|
| Next.js | 16.5.1、`output: "export"`、`images.unoptimized: true`、`trailingSlash: true` | `next.config.ts` |
| Node.js | `engines.node >=22`、CIは22 | `package.json`、`.nvmrc` |
| ビルド成果物 | `out/`（HTML・CSS・JS・画像。約14MB、419ファイル） | `npm run build` |
| サーバー機能 | なし（SSR・API Routes・Server Actions・Middleware・画像最適化サーバーを使わない） | ADR、`next.config.ts` |
| ルート | `/`、`/diagnosis/`、`/types/`、`/privacy/`、`/terms/`、`404.html`。結果は`/diagnosis/`内で表示し、URLを持たない | ビルド出力 |
| Azure設定ファイル | `public/staticwebapp.config.json` → ビルドで`out/staticwebapp.config.json`へコピー | 公式: ビルドをスキップする場合は出力ディレクトリに含める |
| CI/デプロイ | `.github/workflows/ci.yml`（`quality`ジョブと`deploy`ジョブ） | §6 |
| API | なし（Api location は空） | |

`staticwebapp.config.json`の内容:
- `responseOverrides.404`: 存在しないURLは`/404.html`を404で返す。
- `routes`: `/_next/static/*`（ファイル名にハッシュを含む）に長期キャッシュ。
- `globalHeaders`: `X-Content-Type-Options: nosniff`、`X-Frame-Options: DENY`、`Referrer-Policy: strict-origin-when-cross-origin`、`Permissions-Policy`。
- `navigationFallback`は設定しない（ページごとに静的HTMLがあるため不要）。`trailingSlash`も設定しない（既定はリダイレクトなしで`/about`・`/about/`とも表示される）。
- Content-Security-Policyは未設定（Next.jsのインラインスクリプトとApplication Insightsの送信先を含めた検証が必要なため、公開前チェックの検討事項とする。docs/21 §9）。

## 2. Azureアカウント・ディレクトリ・サブスクリプション
### 2.1 ログイン
1. https://portal.azure.com を開く。
2. Azureで使うアカウント（個人のMicrosoftアカウント、または組織アカウント）でサインインする。
3. 右上のアカウント名をクリックし、表示される**メールアドレス**と**ディレクトリ名**を控える（パスワード等はリポジトリ・メモに残さない）。

### 2.2 「テナント 'Microsoft Services' に存在しない」エラーの切り分け
エラー文「選択されたユーザー アカウントは、テナント 'Microsoft Services' に存在しないため、そのテナントのアプリケーションにアクセスできません。」は、Microsoft Entraのエラー**AADSTS50020**に当たる。Microsoftの公式トラブルシューティング（AADSTS50020、2026-01-28更新）では、主な原因として次を挙げている。

- **原因A（個人のMicrosoftアカウントで、Azureのディレクトリがない）**: Outlook.com・Hotmail等の個人アカウントでサインインすると、既定で「Microsoft Services」テナントにつながる。そこには操作できるディレクトリがなく、公式には「想定どおりの動作」とされる。以前は個人アカウントにディレクトリが自動で作られたが、現在はこの動作が変更されている。
  - **対処**: Azureアカウントを作成する（Azure無料アカウントのサイトで「Azure を無料で試す」等から登録）。登録時にテナント（ディレクトリ）が作られ、本人がグローバル管理者になる。
- **原因B（別のアカウント・別のテナントでサインインしている）**: ブラウザーに別の個人アカウントや組織アカウントのセッションが残っている。
  - **対処**: いったんサインアウトし、InPrivateウィンドウ（または別ブラウザー）で目的のアカウントだけでサインインし直す。エラーに表示された`User account`と`Identity provider`が想定した組み合わせか確認する。

切り分け手順:
1. **現在のディレクトリを確認**: Azure Portal右上の歯車（設定）→「ポータルの設定」→「ディレクトリ + サブスクリプション」。「現在のディレクトリ」に表示される名前を確認する。
2. **使えるディレクトリを確認・切り替え**: 同じ画面の「すべてのディレクトリ」に一覧が出る。目的のディレクトリの行の「切り替え」を押す。
   - 一覧が「Microsoft Services」だけ、または空 → 原因A。手順4へ。
3. **サブスクリプションを確認**: ポータル上部の検索で「サブスクリプション」を開く。状態が「有効」のものがあれば§3へ進める。
4. **アカウントの種類を確認**: 
   - 個人のMicrosoftアカウント（@outlook.jp、@hotmail.com、@gmail.com等で作ったMicrosoftアカウント）: 自分でAzureアカウント（サブスクリプション）を作成する（§2.4）。
   - 組織アカウント（会社・学校のアカウント）: 組織のAzure管理者にサブスクリプションとアクセス権を依頼する。自分では作成しない。
   - 同じメールアドレスで個人用と組織用の両方がある場合、サインイン時に表示される選択肢（「職場または学校アカウント」/「個人用アカウント」）を確認する。
5. **それでも解決しない場合**: 次を控えて、Azure Portalの「ヘルプとサポート」（サインインできない場合はAzureのサポートページ）から、請求・サブスクリプションの問い合わせを作成する。
   - エラー全文、エラーコード（AADSTS50020）、Correlation ID・タイムスタンプ（エラー画面の詳細に表示）
   - 使ったアカウントの種類（個人/組織）と、表示されたディレクトリ一覧
   - パスワード・認証コードは伝えない・書かない。

誤った対処（行わない）: 「Microsoft Services」テナントにユーザーを追加することはできないし、解決策ではない。他人の組織テナントへのゲスト招待を依頼するのも、本サービスの運用形態としては不適切。

### 2.3 必要な権限
- リソースグループとStatic Web Appを作成できる権限（サブスクリプションまたはリソースグループの**共同作成者（Contributor）**以上）。自分で作ったサブスクリプションなら所有者なので追加設定は不要。
- GitHubリポジトリ`H4y4t0/riasec-diagnosis`の**Admin**（Secret・Variableの登録に必要）。

### 2.4 サブスクリプションがない場合
- Azureの無料アカウント（公式ページ、2026-12-11確認）: 新規利用者向けに30日間使える200米ドル相当のクレジット、12か月の無料枠、常時無料のサービスがある。登録には電話番号、クレジットカードまたはデビットカード（プリペイド不可）、MicrosoftアカウントまたはGitHubアカウントが必要。一時的に1ドルの承認が行われる場合がある。
- 同ページではStatic Web Apps（100GB帯域、カスタムドメイン2個、アプリあたり0.5GB）が「常時無料」のサービスとして挙げられている。無料試用の終了後にサブスクリプションを継続する条件（従量課金への切り替え等）は登録時・試用終了時の画面で確認する。**切り替え・有料サービスの作成は利用者の判断で行う**（Claude Codeは行わない）。
- 予算アラートの設定を推奨: 「コストの管理と請求」→「予算」→ 月額の予算（例: 100円）と通知先メールを設定する。

### 2.5 Freeプランの制限（公式、2026-12-11確認）
出典: Microsoft Learn「Azure Static Web Apps quotas」（2026-09-28更新）、「Azure Static Web Apps hosting plans」（2026-01-23更新）。
| 項目 | Free | Standard |
|---|---|---|
| 想定用途 | 個人プロジェクト向け | 本番アプリ向け |
| 帯域幅（月） | 100GB | 100GB |
| 帯域幅の超過 | **超過購入不可**（超過時の扱いは公式に明記なし） | 1GBあたり0.20米ドル |
| アプリサイズ（1環境） | 250MB | 500MB |
| 全環境の合計 | 500MB | 2GB |
| ステージング（プレビュー）環境 | 3 | 10 |
| カスタムドメイン | 2 | 5（plansページ）/6（quotasページ。資料間で不一致） |
| 無料SSL証明書（自動更新） | あり | あり |
| SLA | なし | あり |
| ファイル数 | 15,000 | 15,000 |
| リクエストサイズ | 30MB | 30MB |
| サブスクリプションあたりのアプリ数 | 10 | 100 |

本サイトの`out/`は約14MB・419ファイルで、Freeの容量に十分収まる。CIは150MiBで警告、200MiBで失敗させる（docs/02 §5.2）。

**Standardへの変更が必要になる条件**（公式plansページ）: 想定トラフィックが帯域幅上限を超える、容量上限を超える、正式なサポートやSLAが必要、ステージング環境が4つ以上必要、等。プランは「設定」→「ホスティング プラン」で変更できるが、**有料のため利用者の承認なしに変更しない**。

## 3. Static Web Appの作成（Azure Portal）
基本方針: GitHub Actionsのワークフローは**リポジトリで管理する`ci.yml`だけ**にする。Azureにワークフローを自動生成させない（二重管理・二重デプロイを防ぐ）。

1. Azure Portal上部の検索で「**Static Web Apps**」を開き、「**+ 作成**」（Create）を選ぶ。
2. **基本**タブ:
   | 項目 | 入力値 |
   |---|---|
   | サブスクリプション | §2で確認したもの |
   | リソース グループ | 「新規作成」→ `rg-riasec-diagnosis`（RIASEC診断専用） |
   | 名前 | `riasec-diagnosis`（使用中なら`riasec-diagnosis-mu`等） |
   | プランの種類 | **Free** |
   | Azure Functions とステージングの詳細（リージョン） | 東アジア（East Asia）等の近い地域。静的コンテンツは世界に分散配信されるため配信性能への影響は小さい |
   | ソース（デプロイの詳細） | **その他（Other）** |
3. 「ソース」で**その他（Other）**を選ぶと、GitHubの選択欄とビルドの詳細（App location等）は表示されず、ワークフローも作られない。
   - 画面に「その他」がない場合（ポータルの変更）: 「GitHub」を選んで作成すると、Azureがリポジトリへ`azure-static-web-apps-*.yml`を自動コミットする。この場合はそのファイルを**PRで削除**し、自動作成されたGitHub Secret（`AZURE_STATIC_WEB_APPS_API_TOKEN_<ランダム>`）も削除して§5の名前で登録し直す。`scripts/validate_project.py`は`ci.yml`以外のデプロイワークフローを検出するとCIを失敗させる。
   - 参考: 公式のNext.js静的エクスポート手順（ソースにGitHubを選ぶ例）では App location `/`、Api location 空欄、Output location `out` とされている。本リポジトリは**ビルド済みの`out/`をアップロードする方式**のため、これらはワークフロー側（§6）で`app_location: site`、`api_location: ""`、`output_location: ""`、`skip_app_build: true`と指定する。
4. **デプロイ構成**タブ（表示される場合）: デプロイ承認ポリシーは「**デプロイ トークン**」（公式の推奨）。
5. **詳細**・**タグ**タブは既定のまま。
6. 「**確認および作成**」→「**作成**」。
7. 作成後「**リソースに移動**」。概要ページに**URL**（`https://<ランダム>.azurestaticapps.net`）が表示されることを確認する（完了条件）。この時点では中身がないため、既定の案内ページが出る。

## 4. デプロイトークンの取得
1. Static Web Appの**概要**ページで「**デプロイ トークンの管理**」（Manage deployment token）を選ぶ。
2. 表示されたトークンの「クリップボードにコピー」を選ぶ。
3. そのまま§5へ進む。トークンをファイル・チャット・メモ・スクリーンショットに残さない。

再発行: 同じ画面で「**トークンのリセット**」（Reset token）→ 新しいトークンをコピー → §5の手順でSecretを更新する。公式資料は、リセット後に自動デプロイを続けるにはGitHubのSecretを新しい値に更新する必要があるとしている。

## 5. GitHub Secretの登録
1. https://github.com/H4y4t0/riasec-diagnosis を開く。
2. 「**Settings**」を開く。
3. 左メニュー「Security」の「**Secrets and variables**」を開く。
4. 「**Actions**」を選ぶ。
5. 「Secrets」タブで「**New repository secret**」を選ぶ。
6. Name: `AZURE_STATIC_WEB_APPS_API_TOKEN`
7. Secret: §4でコピーしたトークンを貼り付け、「**Add secret**」。
8. 完了条件: Repository secretsの一覧に`AZURE_STATIC_WEB_APPS_API_TOKEN`が表示される（値は表示されない）。

注意:
- GitHubの公式資料では、Fork元からのPRで起動したワークフローには（`GITHUB_TOKEN`を除き）Secretが渡されない。本リポジトリの`deploy`ジョブはPRでは動かない（§6）。
- トークンはGitHubがログ上で自動的にマスクする。ワークフローではトークンを表示しない。
- 漏えいが疑われるとき: すぐに§4の「トークンのリセット」を行い、Secretを更新する（docs/21 §6）。

## 6. GitHub Actions（実装済み）
ファイル: `.github/workflows/ci.yml`（Azureが自動生成するワークフローは使わない）。

| ジョブ | 実行条件 | 内容 |
|---|---|---|
| `quality`（必須チェック） | PR（main宛て）、`autonomous/**`とmainへのpush、手動実行 | 文書検証 → ランナー回帰テスト → `npm ci` → Lint → 型チェック → 単体テスト → 本番ビルド → `out/`の容量・ファイル数・必須ファイル確認 → E2E（Playwright同梱Chromium）→（デプロイ有効時のみ）`out/`をArtifact `static-site`として保存 |
| `deploy` | `quality`成功（`needs: quality`）**かつ** mainへのpushまたはmainでの手動実行 **かつ** Repository Variable `AZURE_SWA_DEPLOY_ENABLED`が`true` | Artifactを取得 → Secretの有無を確認 → `Azure/static-web-apps-deploy@v1`で`out/`をそのままアップロード（`skip_app_build: true`、Azure側で再ビルドしない） |

安全設計:
- **公開ゲート**: Variable未設定（空文字）や`false`ではdeployはスキップされる。初期状態は未設定（＝デプロイしない）。GitHubの式の文字列比較は大文字小文字を区別しないため、`TRUE`も有効扱いになる点に注意。
- **PRではデプロイしない**: `pull_request`ではdeployの条件が常に偽。プレビュー環境も作られない（Azureはpull_requestで動くワークフローに対してステージング環境を作るが、本構成ではPRでデプロイActionを実行しない）。
- **Fork対策**: `pull_request_target`を使わない（`validate_project.py`が禁止を検査）。Fork PRにはSecretが渡らない。
- **最小権限**: ワークフロー全体`permissions: contents: read`。deployジョブも`contents: read`だけ。
- **二重ビルドなし**: qualityでビルド・テストした`out/`をそのまま配置する。
- **同時実行**: mainでは実行中のrunをキャンセルしない。deployは`mu-deploy-production`グループで1つずつ実行。
- **重複ワークフローの禁止**: `ci.yml`以外に`static-web-apps-deploy`を使うワークフローがあると`validate_project.py`（qualityの最初のステップ）が失敗する。
- **環境**: deployはGitHubの`production`環境として記録される（Settings → Environmentsで履歴を確認でき、必要なら承認者を設定できる）。
- 使用Action: `actions/checkout@v4`、`actions/setup-python@v5`、`actions/setup-node@v4`（既存のまま）、`actions/upload-artifact@v7`、`actions/download-artifact@v8`、`Azure/static-web-apps-deploy@v1`（2026-12-11時点の各安定メジャー版。既存3つの更新は別作業）。

## 7. 初回デプロイ（公開判断の後に実施）
**前提**: 公開リリースゲートが利用者判断で開いていること（LC-008、B-004、B-006の解消）。それまでは行わない。
1. §3〜§5が完了していることを確認する。
2. GitHub → Settings → Secrets and variables → Actions → 「**Variables**」タブ → 「**New repository variable**」。
   - Name: `AZURE_SWA_DEPLOY_ENABLED`
   - Value: `true`
3. デプロイを起動する（どちらか）:
   - mainへ何かがマージされるのを待つ（以後はmainへのマージごとに自動デプロイ）。
   - または Actions → 「M&U CI」→「**Run workflow**」→ Branch: `main` →「Run workflow」。
4. Actionsの実行で`quality`と`deploy`が両方緑になることを確認する（完了条件）。
5. Azure Portalの概要のURLを開き、トップ・診断・タイプ一覧・プライバシー・規約・存在しないURL（404）が表示されることを確認する（docs/21 §9のチェックリスト）。

デプロイを止めたいとき: Variable `AZURE_SWA_DEPLOY_ENABLED`を`false`にする（または削除）。以後のmainマージではdeployがスキップされる。公開済みのサイトはそのまま残る（docs/21 §7）。

## 8. Application Insights（作成は利用者判断。未配線）
既存方針（ADR-008、docs/02 §6）: Application Insights JavaScript SDKでページビューと固定イベント（diagnosis_start・diagnosis_complete・share_card_save）だけを送る。回答・スコア・2文字コードは送らない。Cookie・SDKストレージは無効。

実装の現状:
- `src/components/Analytics.tsx`はビルド時の`NEXT_PUBLIC_APPINSIGHTS_CONNECTION_STRING`があるときだけSDKを読み込む。未設定なら外部通信しない。
- 現在の`ci.yml`はこの変数を設定しない。つまり**デプロイされるサイトは計測なし**で動く。
- 配線には次が必要なため、別タスク（T-039）とする: (1) 利用者によるリソース作成と課金条件の承認、(2) 接続文字列をRepository Variableとしてmainのビルドだけに渡す変更、(3) E2Eの「外部通信なし」テストとの整合（計測ありのビルドでは送信先がある）。

作成手順（利用者が承認した場合）:
1. Azure Portal →「リソースの作成」→「監視と診断」→「**Application Insights**」。
2. サブスクリプション、リソースグループ`rg-riasec-diagnosis`、名前`appi-riasec-diagnosis`、リージョンを指定。ワークスペースベース（Log Analyticsワークスペース。指定しなければ自動作成）。「確認および作成」。
3. 概要の「基本」→「**接続文字列**」をコピー（接続文字列は公開ページに埋め込まれる値で、秘密情報ではないが、Variableで管理する）。
4. **日次上限**: Application Insightsと基盤のLog Analyticsワークスペースの**両方**に設定する（実効値は小さい方）。ワークスペース →「使用量と推定コスト」→「1日の上限」→ オン → 例: 0.1GB/日。ポータル作成時の既定は100GB/日のため必ず下げる。上限を超えて収集された分も課金される点に注意。
5. 課金の目安（Azure Monitor料金ページ、2026-12-11確認）: Analytics Logsの最初の5GB/月は課金アカウント単位で無料。保存はApplication Insightsのデータで90日まで追加料金なし。超過は従量課金。予算アラートを設定する。
6. IPアドレスの扱い・保持期間は、作成前にdocs/09の参照資料（IP collection、data retention/privacy）で確認する。

## 9. 参考資料（2026-12-11確認）
- Next.js静的エクスポートのデプロイ: https://learn.microsoft.com/ja-jp/azure/static-web-apps/deploy-nextjs-static-export
- Next.jsの概要: https://learn.microsoft.com/ja-jp/azure/static-web-apps/nextjs
- ビルド構成（`skip_app_build`）: https://learn.microsoft.com/ja-jp/azure/static-web-apps/build-configuration
- 設定ファイル: https://learn.microsoft.com/ja-jp/azure/static-web-apps/configuration
- デプロイトークン: https://learn.microsoft.com/ja-jp/azure/static-web-apps/deployment-token-management
- クォータ: https://learn.microsoft.com/ja-jp/azure/static-web-apps/quotas
- プラン: https://learn.microsoft.com/ja-jp/azure/static-web-apps/plans
- AADSTS50020: https://learn.microsoft.com/ja-jp/troubleshoot/entra/entra-id/app-integration/error-code-aadsts50020-user-account-identity-provider-does-not-exist
- ディレクトリの切り替え: https://learn.microsoft.com/ja-jp/azure/azure-portal/set-preferences
- GitHub Actionsの変数（`vars`）: https://docs.github.com/ja/actions/learn-github-actions/variables
- GitHub ActionsのSecret: https://docs.github.com/ja/actions/security-for-github-actions/security-guides/using-secrets-in-github-actions
- Application Insightsリソース: https://learn.microsoft.com/ja-jp/azure/azure-monitor/app/create-workspace-resource
- 日次上限: https://learn.microsoft.com/ja-jp/azure/azure-monitor/logs/daily-cap
- 未確認事項: 作成画面の「ソース: その他」と「デプロイ承認ポリシー」は今回読んだ公式ページに記載がなく、画面で確認する（§3の代替手順を用意）。Freeプランで帯域100GBを超えた場合の扱い（停止・制限）は公式に明記がない。
