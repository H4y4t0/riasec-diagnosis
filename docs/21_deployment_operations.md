<!--
Project: RIASEC診断
Version: 0.1.0
Updated: 2026-12-11
Status: デプロイ運用・障害対応手順（T-038）。Azure上での実地確認は初回デプロイ後に追記する。
-->
# 21. デプロイ運用・復旧手順書

- サービス名: RIASEC診断
- 文書バージョン: 0.1.0
- 更新日: 2026-12-11
- 前提: `docs/20_azure_static_web_apps_deployment.md`の構築が完了し、`AZURE_SWA_DEPLOY_ENABLED=true`になっていること（公開判断後）。それまではdeployジョブは常にスキップされる。
- 注意: 本書の手順はローカル検証とGitHub上のワークフロー定義に基づく。**Azure上での実動作は未確認**（2026-12-11時点でリソース未作成）。初回デプロイ時に結果を追記する。

## 1. mainへのマージからデプロイまで
1. 作業ブランチ（`autonomous/*`等）からmain宛てにPRを作る。
2. PRでは`quality`だけが動く（deployはスキップ）。`quality`が成功しないとマージできない（main保護ルールの必須チェック）。
3. PRをsquash mergeする（自律開発では`autonomous/merge-approved-pr.ps1`）。
4. mainへのpushで「M&U CI」が再び動き、`quality`（ビルド・テスト）→ 成功時のみ`deploy`の順に実行される。
5. `deploy`が成功すると、数分以内に本番URLへ反映される。

## 2. 実行状況の確認
- **CI**: GitHub → 「Actions」→「M&U CI」→ 対象の実行（コミットメッセージで識別）。`quality`の各ステップのログを開ける。
- **Deploy**: 同じ実行の`deploy`ジョブ。`Deploy to Azure Static Web Apps`ステップが成功（緑）になっていること。ログの末尾に結果が出る（初回デプロイ時に表示内容を本書へ追記する）。
- **履歴**: GitHub → Settings → Environments → `production`、またはリポジトリトップ右の「Deployments」。
- **Azure Portal**: Static Web App →「概要」でURLと状態、「環境」で本番環境（Production）の最終更新を確認する。
- コマンドで確認（任意）: `gh run list --workflow ci.yml --branch main --limit 5`、`gh run view <run-id> --log-failed`。

## 3. ビルド・テスト失敗時（qualityが赤）
| 失敗ステップ | 主な原因 | 対処 |
|---|---|---|
| Validate project documents and policy | 文書・方針・ワークフロー構成の検査違反（例: Azure自動生成ワークフローが追加された） | エラー文の項目を修正。自動生成ワークフローはPRで削除（docs/20 §3） |
| Install dependencies | `package-lock.json`不一致、npmの一時障害 | lockを確認。一時障害なら再実行（§5） |
| Lint / Typecheck / Unit tests | コードの不具合 | ローカルで同じコマンドを実行して修正 |
| Production build | Static Exportできない機能の追加等 | `next.config.ts`の方針（SSR・API等を使わない）を確認 |
| Check static output size and Azure config | 容量・ファイル数超過、`staticwebapp.config.json`が`out/`にない | 画像の圧縮等。設定ファイルは`public/`に置く |
| Install Playwright browser / E2E tests | ブラウザー取得の一時障害、画面の回帰 | 一時障害なら再実行。回帰ならローカルで`npm run build && npm run test:e2e` |

qualityが失敗した場合、deployは実行されない（本番は直前の状態のまま）。

## 4. デプロイ失敗時（deployが赤）
| 症状（ログ） | 原因 | 対処 |
|---|---|---|
| `Repository secret AZURE_STATIC_WEB_APPS_API_TOKEN is not set` | Secret未登録・名前の誤り | docs/20 §5で登録 |
| デプロイActionが認証エラー（トークン無効等） | トークンのリセット後にSecretを更新していない、別のStatic Web Appのトークン | docs/20 §4でトークンを取得し直し、§6でSecretを更新 |
| `Unable to download artifact` / `static-site`が見つからない | qualityのアップロード条件と食い違い（Variableの値の変更直後など）、保存期間（7日）切れの再実行 | mainで「Run workflow」から実行し直す |
| アップロード容量・ファイル数の上限エラー | Freeの上限（250MB・15,000ファイル） | 成果物を削減。Standardへの変更は利用者の承認が必要（docs/20 §2.5） |
| Azure側の一時的な障害 | サービス障害 | Azureの状態ページを確認し、時間をおいて再実行 |

deployが失敗した場合も、本番には直前に成功したデプロイの内容が残る。

## 5. 再実行
- 失敗したジョブだけ: Actions → 対象の実行 →「Re-run jobs」→「**Re-run failed jobs**」。
- 最新のmainをデプロイし直す: Actions →「M&U CI」→「**Run workflow**」→ Branch `main`。qualityからやり直す。
- deployの条件はmainだけなので、他ブランチで「Run workflow」してもデプロイされない。

## 6. デプロイトークンの更新・漏えい対応
定期更新（例: 年1回）または漏えいが疑われるとき:
1. Azure Portal → Static Web App →「概要」→「デプロイ トークンの管理」→「**トークンのリセット**」。
2. 新しいトークンをコピー。
3. GitHub → Settings → Secrets and variables → Actions → `AZURE_STATIC_WEB_APPS_API_TOKEN`の鉛筆アイコン → 新しい値を貼り付け →「Update secret」。
4. Actions →「Run workflow」（main）でデプロイが成功することを確認する。
漏えい時は手順1を最優先で行う。トークンがコミットに含まれた場合は、リセットしたうえで履歴からの除去を検討する（リセットが先）。

## 7. 直前の正常バージョンに戻す（ロールバック）
Azure Static Web Appsの本番環境は「最後に成功したデプロイ」を配信する。戻すときは**mainの内容を正常だった状態に戻し、通常のデプロイで上書きする**。
1. 問題を起こしたPRを特定する（Actionsのdeploy履歴、またはPR一覧）。
2. GitHubで該当PRを開き、「**Revert**」ボタンを押す。取り消し用のPRが作られる。
3. 取り消しPRの`quality`が成功したらマージする。mainへのpushで自動的にdeployが動き、前の内容に戻る。
   - 自律開発では、`git revert <コミット>`を`autonomous/<ID>-revert-...`ブランチに作り、`publish-pr.ps1`→`merge-approved-pr.ps1`で同じ流れになる。mainへの直接push・force pushはしない。
4. 複数のコミットを戻す場合は、新しい順にrevertするか、正常だったコミットの内容をrevertでまとめて戻す。
5. 緊急で以後のデプロイを止めたいとき: Variable `AZURE_SWA_DEPLOY_ENABLED`を`false`にする。公開済みの内容は残るので、戻したい場合は上記のrevertと併用する（revertのデプロイ時は一時的に`true`に戻す）。
6. 戻したら§9の公開後確認を行い、原因をdocs/records等に記録する。

## 8. カスタムドメイン・SSL（B-006の判断後）
公式（Custom domains、2026-12-11確認）: 自動生成ドメインと追加したカスタムドメインには無料のSSL/TLS証明書が自動で作られる。自動更新にはドメインが公開インターネットでこのStatic Web Appに解決される必要がある。Freeは2個まで。
- **サブドメイン（例: www.example.jp）**:
  1. Azure Portal「概要」のURL（`<名前>.azurestaticapps.net`）をコピー。
  2. ドメイン登録業者のDNSで `CNAME`、ホスト`www`、値=コピーしたドメイン名 を追加。
  3. Azure Portal →「設定」→「カスタム ドメイン」→「+ 追加」→「その他のDNSのカスタム ドメイン」→ `www.example.jp` → ホスト名レコードの種類「CNAME」→「追加」。
  4. 反映に時間がかかる（公式: 数日かかる場合がある）。
- **ルートドメイン（例: example.jp）**:
  1. 「+ 追加」→ `example.jp` →「次へ」→ ホスト名レコードの種類「TXT」→「コードの生成」→ コピー。
  2. DNSに`TXT`（ホスト`@`、値=生成コード）を追加。
  3. 検証後、`ALIAS`（ホスト`@`、値=`https://`を除いたURL）を追加する。ALIASに対応しない業者では`A`レコード（値=「概要」→「JSON ビュー」の`stableInboundIP`）だが、公式は世界分散の利点を失うとしている。
  4. 反映は最大72時間程度。
- **SSLの確認**: ブラウザーでhttpsのURLを開き、鍵アイコン → 証明書の発行先が当該ドメインであることを確認。「カスタム ドメイン」画面で状態が「準備完了」になっていること。
- ドメインの取得・購入は利用者の判断（B-006）。

## 9. 本番公開前のチェックリスト
- [ ] 公開リリースゲートの解消（LC-008、B-004、B-006。docs/15 §7、`.autonomous-dev/BLOCKERS.md`）
- [ ] B-003（設立時の商号調査）の扱いを利用者が判断済み
- [ ] Azureリソース作成・Secret登録済み（docs/20 §3〜§5）
- [ ] mainの最新`quality`が成功
- [ ] `out/`容量がCIログで確認済み（Free 250MBに対し余裕がある）
- [ ] プライバシーポリシー・利用規約の内容（Application Insightsの有無に合わせる）
- [ ] Content-Security-Policy等の追加ヘッダーの要否を判断（docs/20 §1）
- [ ] Application Insightsを使うか判断（使う場合はT-039、日次上限・予算アラート）
- [ ] 予算アラートの設定（docs/20 §2.4）

公開直後の確認（Azure上で実施）:
- [ ] トップ、`/diagnosis/`、`/types/`、`/privacy/`、`/terms/`が表示される
- [ ] 末尾スラッシュなし（`/diagnosis`）でも表示される
- [ ] 存在しないURLで404ページが出て、ステータスが404
- [ ] 診断を最後まで行い、結果と共有カード保存が動く
- [ ] 開発者ツールのネットワークで、回答・スコア・結果コードが外部に送られていない
- [ ] レスポンスヘッダーに`X-Content-Type-Options: nosniff`等が付く
- [ ] スマートフォン実機で表示・操作できる
- [ ] httpsで証明書エラーがない

## 10. 公開後の監視・運用
- **毎月**: Azure Portal → Static Web App →「メトリック」で帯域（データ転送量）を確認する。Freeは月100GBで超過購入ができないため、50GB程度に近づいたらStandard移行を検討する（利用者判断）。
- **コスト**: 「コストの管理と請求」→「コスト分析」。予算アラートの通知を受けたら原因を確認する。
- **Application Insights**（導入した場合）: 取込量、日次上限の到達、固定イベント以外が送られていないこと。
- **依存関係**: npmの脆弱性（`npm audit`）、Actionのメジャー更新は通常の開発タスクとしてPRで行う。
- **トークン**: §6の定期更新。
- **障害時**: §3〜§7。対応内容は`.autonomous-dev/DAILY_REPORT.md`またはdocs/recordsに記録する。
