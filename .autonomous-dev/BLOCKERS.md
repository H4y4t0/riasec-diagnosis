# BLOCKERS

## Active blockers

| ID | 内容 | 種別 | 影響 | Claude Codeができること | 人手対応 | 状態 |
|---|---|---|---|---|---|---|
| B-001 | キャラクター画像の生成元・モデル・利用条件が未確定 | 権利 | 公開/商用利用 | 画像加工・ローカル実装の準備、証跡整理 | Adobe Express等の元履歴・利用条件確認 | OPEN |
| B-002 | M&Uロゴの作成履歴・利用条件が未確定 | 権利 | 法人名/ブランド利用 | ロゴの原本/派生版管理 | 作成元・利用規約・権利者確認 | OPEN |
| B-003 | M&U商号・RIASEC診断の商標クリアランス未完了 | 法務 | ブランド/公開 | 検索手順・候補類似商標の記録 | J-PlatPat正式確認・必要に応じ専門家 | OPEN |
| B-004 | Holland/O*NET/SDS/JILPT資料の法的最終確認 | 法務 | 質問・説明文の公開 | 公開資料の調査・出典管理 | 必要に応じ弁護士等による確認 | OPEN |
| B-005 | Azure Static Web Apps/Application Insightsリソース未作成 | 外部設定 | 公開・解析の実運用 | コード・IaC案・接続手順の準備のみ | Azureポータルでの作成/契約/課金確認 | OPEN |
| B-006 | 独自ドメイン・本番公開の決定が未了 | 公開 | リリース | 公開前チェックリスト作成 | ドメイン選定・購入・公開承認 | OPEN |

## 初回セットアップ時の条件
- GitHubリポジトリの初期ベースラインが未commit、または作業ツリーがdirtyの場合はT-000で停止する。人手で不要な変更をcommit/stashしてcleanにした後、再開する。Claude Codeは初回ベースラインを推測して一括commitしない。

## 運用上のブロッカー
- Claude Code Proの利用上限に達した場合は利用再開時刻を記録し、最大60分間隔で再確認する。
- Claude認証失敗時は自動ログインを試みず、利用者の手動再ログイン待ちにする。
- Windows PCが停止/ログアウト/ネットワーク切断の場合は自律実行できない。
- `.autonomous-dev/STOP`が存在する場合は、利用者の再開操作まで停止する。

## Resolution rule
ブロッカーが解消したら、解消根拠・日時・対応者を追記し、状態をCLOSEDへ更新する。法務/権利の最終判断をAIの推測でCLOSEDにしない。


### GH-SETUP-001 — GitHub自律PR運用の初期設定待ち
- 内容: 初期baselineをmainへpushした専用GitHubリポジトリ、GitHub CLI認証、`quality` required checkを設定するmain branch protectionが必要。
- 状態: OPEN（初回セットアップ前）
- 対応: 利用者がGitHubリポジトリを準備し、初期baselineをmainへpush。`gh auth login`後に`autonomous/setup-check.ps1`を実行。mainの保護ルールでPR必須・`quality`必須・force push禁止・branch deletion禁止・管理者バイパス禁止を設定する。設定後にsetup-checkとPRのqualityチェックを確認して解消する。
- 注意: 認証トークン、秘密情報、remote URLはこのファイルへ記録しない。
