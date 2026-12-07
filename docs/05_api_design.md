<!--
Project: RIASEC職業興味診断サイト
Version: 0.3.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# 05. API設計書

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.3.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 1. MVP方針
MVPではアプリケーション独自のバックエンドAPIを設けない。診断はブラウザー内で完結し、回答・スコア・結果をサーバーへ送信しない。したがってAPIエンドポイント一覧、認証方式、サーバー側レート制限は「該当なし」とする。

## 2. ブラウザー内の機能契約
| 機能 | 入力 | 出力 | エラー |
|---|---|---|---|
| `validateAnswers` | Question[], AnswerMap | valid/errors | 不正ID、欠損、範囲外 |
| `calculateScores` | 承認済みQuestion[], AnswerMap | ScoreSet | 不正入力は例外またはResult型 |
| `rankTypes` | ScoreSet | RankedType[] | 6コード欠落 |
| `buildResult` | ScoreSet, RankedType[] | DiagnosisResult | 不整合 |
| `exportShareCard` | DiagnosisResult | PNG Blobまたは失敗結果 | Canvas/画像読み込み失敗 |

関数名は設計上の仮称。実装時の命名変更は詳細設計とテストを同時更新する。

## 3. 将来API
履歴保存や個別結果URLを導入する場合は別ADRで設計する。最低限、データ主体、目的、保存項目、保存期間、削除、認証、認可、CSRF、レート制限、暗号化、監査、漏えい時対応を定義する。MVPで先行実装しない。

## 4. HTTPエラー
独自APIが存在しないためMVPのAPIエラーコードは定義しない。静的ホストの404/5xxはホスティングサービス側の設定・監視範囲とし、採用サービス決定後に運用手順へ反映する。
