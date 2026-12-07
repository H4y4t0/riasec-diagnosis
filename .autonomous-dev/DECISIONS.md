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
- 影響: ADR-007、docs/16、CLAUDE.md、`.claude/settings.json`、自律ランナー、setup-check。
