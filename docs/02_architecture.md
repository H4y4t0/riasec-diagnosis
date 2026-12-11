<!--
Project: RIASEC職業興味診断サイト
Version: 0.3.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# 02. システムアーキテクチャ設計書

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.3.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 1. 目的・設計原則
個人開発で維持可能な小規模Webアプリケーションとする。MVPではサーバー機能・DB・認証を持たない構成を第一候補とする。必要になるまで複雑性を導入しない（YAGNI）。

## 2. 採用構成（ユーザー承認済み）
- UI: Next.js App Router + React + TypeScript
- スタイル: CSS Modules（ユーザー承認済み構成）
- 診断定義: バージョン管理されたTypeScript/JSONデータ
- 状態: Reactのクライアント状態 + sessionStorage。診断途中の回答と現在位置を同一タブ内の再読み込み復元用に一時保存する
- 採点: 純粋関数としてブラウザー内で実行
- 結果カード: HTML/SVGベースのカードを描画し、PNGに変換してダウンロード
- テスト: Vitest（単体）+ Playwright（E2E）
- CI: GitHub Actionsでlint/typecheck/test/build
- 配信: Azure Static Web Apps Freeを第一候補とし、Next.js `output: export` による静的HTMLエクスポートで配信
- アクセス解析: Azure Application Insights JavaScript SDKを採用。Cookie/SDKストレージを無効化し、定義済み固定イベントのみ送信。回答値・診断結果・RIASECコードを送信しない

採用理由・代替案・制約は`11_adr.md` ADR-001〜003、ADR-006〜008を参照。

## 3. 論理構成
```mermaid
flowchart TD
  Browser[利用者ブラウザー]
  Pages[Next.js画面]
  Content[静的コンテンツ・質問定義]
  State[診断回答状態]
  Scoring[採点純粋関数]
  Result[診断結果モデル]
  Card[結果カード描画・PNG保存]
  Browser --> Pages
  Pages --> Content
  Pages --> State
  State --> Scoring
  Scoring --> Result
  Result --> Pages
  Result --> Card
```

## 4. データフロー
1. ビルド済みの質問定義・タイプ説明をブラウザーへ配信する。
2. 利用者が選択した回答はブラウザー内の状態として保持し、同一タブ内の再読み込み復元のためsessionStorageへ一時保存する。
3. 完了操作時に入力検証を行う。
4. 採点関数が6タイプのスコアを計算する。
5. 結果モデルを画面とカードに渡す。
6. 画像保存時はブラウザー内で画像化する。
7. MVPでは回答・スコア・2文字診断コードをサーバーへ送信しない。Application Insightsへ送るのはページビューと固定イベント名のみとし、回答や結果をイベントプロパティに含めない。

## 5. デプロイ方式（第一候補）
| 項目 | 提案 | 注意点 |
|---|---|---|
| ホスト | Azure Static Web Apps Free | 100GB/月帯域幅、単一環境250MB、合計500MB、カスタムドメイン2個等。SLAなし。上限超過時に配信停止の可能性 |
| ビルド | GitHub Actions | GitHub側のActions利用枠・保存容量はAzure枠と別に確認 |
| Next.js | 静的HTMLエクスポート | SSR、API Routes、Server Actions、リクエスト時動的処理等をMVPで使わない |
| 解析 | Application Insights | 5GB/月のLog Analytics無料データ取込枠は課金アカウント単位。超過課金に注意。日次上限・アラートを設定 |

Azure Static Web AppsのFreeプランは個人/趣味用途向けであり、SLAはない。アクセス増加時にStandardへ移行する条件を運用チェックリストで管理する。

## 5.1 デプロイ候補
| 候補 | 利点 | 注意点 | 状態 |
|---|---|---|---|
| Azure Static Web Apps Free | Azure無料枠を活用し、静的Next.jsをGitHub Actionsで公開できる | 帯域/容量上限、SLAなし、超過時配信停止。第一候補 | 第一候補 |
| Vercel | Next.jsとの親和性、導入容易性 | プラン・商用条件・利用量・規約を契約時に確認 | 代替候補 |
| Cloudflare Pages/Workers | 静的配信・エッジ構成の選択肢 | Next.js機能対応・アダプター制約を確認 | 比較候補 |
| GitHub Pages等の静的ホスト | 静的サイトなら単純 | Next.js機能制限、ルーティング・画像最適化の制約 | 比較候補 |

Azure Static Web Apps Free + Next.js Static Exportを採用する（ユーザー承認済み）。無料枠・料金・クォータは変更され得るため、公開時および定期的に公式情報を再確認する。Next.js静的出力ではサーバー依存機能を使わない。

### 5.1.1 デプロイ実装（2026-12-11、T-038、ADR-014）
- `.github/workflows/ci.yml`の`quality`でビルド・テストした`out/`をArtifactで`deploy`へ渡し、`Azure/static-web-apps-deploy@v1`（`skip_app_build: true`）で再ビルドせずに配置する。deployはmainのpush/手動実行で、Repository Variable `AZURE_SWA_DEPLOY_ENABLED=true`のときだけ動く（初期状態は無効）。
- `public/staticwebapp.config.json`（404・セキュリティヘッダー・静的ファイルのキャッシュ）を`out/`のルートへ含める。
- 構築手順はdocs/20、運用・復旧はdocs/21。Azureリソースは未作成（B-005）。

### 5.2 250MBアプリ容量の対象とビルド成果物管理
- GitHubリポジトリ上のソースコード全体と、Azureへ配置される公開ファイルは区別する。
- `app_location`はソースコードが存在するリポジトリ内の場所。GitHub Actions上で依存ライブラリをインストールし、ビルドする。
- `node_modules`や開発用TypeScriptソースがそのままAzureへ配置されるわけではない。公開対象はNext.js Static Exportで生成される`out/`を`output_location`として指定する。
- Azureの250MB制限に対しては、`out/`に生成されたHTML・CSS・JavaScript・画像・フォント・その他静的ファイルを合算して管理する。ソースリポジトリやActions実行環境の依存ライブラリ容量をAzureアプリ容量に加算しない。
- `out/`の総容量とファイル数をGitHub Actionsで毎回計測する。M&Uの内部目標は100MB以内、150MBで警告、200MBでデプロイ前の見直しを必須とする。これらはAzureの公式上限ではなく、余裕を確保するための内部基準。
- GitHub Actionsの保存アーティファクト・キャッシュはGitHub側の別クォータで管理する。Azureの250MBとは別枠。
- 最終的なデプロイ可否はAzure側のデプロイ結果を確認し、計測スクリプトだけで容量適合を保証しない。
- 参照: Azure Static Web Apps quotas / build configuration / Next.js static exportの公式資料。


## 6. アクセス解析
- 目的: サイトアクセスと診断ファネルの把握。
- 計測: page_view、diagnosis_start、diagnosis_complete、share_card_save。
- 禁止データ: 回答値、質問ごとの回答、6タイプのスコア、上位2文字コード、自由入力、氏名/メール等。
- SDK設定: CookieとSDKストレージを無効化する。自動収集は必要最小限にし、固定イベントを明示的に送信する。IP/地域情報の利用設定、保持期間、サンプリング、日次上限、アラートを公開前に確認。Cookie無効化時のユニークユーザー/セッション数は精度が制限されるため、ページビューとイベント数を主要KPIとする。
- Application Insightsのデータ取込枠・課金体系はAzure Static Web Apps Freeとは別。月間取込量・日次上限・予算アラートを監視する。SDK側のCookie/ストレージを無効化し、固定イベント名のみ送信する。

## 7. 環境
- local: 開発者PC。Node.js LTSの採用バージョンを`.nvmrc`等で固定する。
- CI: GitHub Actions。Secretsは最小限。MVPでデプロイSecretsが不要なら保持しない。
- production: 選択したホスト。環境変数は必要最小限とし、秘密情報をクライアントバンドルへ含めない。

## 8. セキュリティ境界
MVPはサーバーDB・認証を持たないため、認証情報や診断回答の保管を行わない。静的ファイルに含まれる質問文・採点ルールは利用者が閲覧可能である。問題・不正利用防止のために採点式を秘密にする設計ではない。

## 9. 将来拡張
保存機能等が必要になった時点で、サーバーAPI・DB・同意管理・データ削除・アクセス制御・脅威分析を再設計する。現時点で空のAPI/DB層を先行作成しない。
