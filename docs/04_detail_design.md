<!--
Project: RIASEC職業興味診断サイト
Version: 0.3.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# 04. 詳細設計書

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.3.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


## 1. モジュール構成（推奨）
| モジュール | 責務 | 入力 | 出力 |
|---|---|---|---|
| `content/types` | タイプ説明・カラー・キャラクター参照 | 静的定義 | TypeDefinition |
| `content/questions` | 質問定義 | 静的定義 | Question[] |
| `diagnosis/validation` | 回答検証 | Question[], AnswerMap | ValidationResult |
| `diagnosis/scoring` | 採点 | 承認済み質問定義・回答 | ScoreSet |
| `diagnosis/ranking` | 順位・同点処理 | ScoreSet | RankedType[] |
| `diagnosis/result` | 表示用結果組み立て | ScoreSet, RankedType[] | DiagnosisResult |
| `ui/quiz` | 回答・進捗・ナビゲーション | UIイベント | AnswerMap |
| `ui/result` | 結果表示 | DiagnosisResult | UI |
| `share/card` | カード描画・画像保存 | DiagnosisResult | PNG Blob/保存操作 |

実際のディレクトリ名・実装方式はADR-001承認後に確定する。

## 2. 型・データ契約（概念）
- `RiasecCode`: `'R' | 'I' | 'A' | 'S' | 'E' | 'C'`
- `QuestionId`: 一意な文字列。例 `Q-R-001`（例示であり質問内容の確定を意味しない）
- `Question`: `id`, `text`, `typeCode`, `order`, `reverseScored`（必要な場合のみ）
- `AnswerValue`: 1〜5の整数（5段階回答尺度はユーザー決定済み）
- `AnswerMap`: `Record<QuestionId, AnswerValue>`
- `ScoreSet`: 6コードそれぞれの数値スコア
- `RankedType`: `code`, `score`, `rank`
- `DiagnosisResult`: `scores`, `ranking`, `primaryType`, `secondaryType`, `algorithmVersion`
- `QuizSession`: `schemaVersion`, `questionBankVersion`, `answers`, `currentQuestionIndex`, `updatedAt`（sessionStorage用。個人情報を含めない）

## 3. 入力検証
1. 質問定義に存在するQuestionIdのみを受理する。
2. 回答値は承認済み尺度の範囲内の整数であること。
3. 全必須質問に回答があること。
4. 同一QuestionIdへの回答は最後の有効な選択値を採用する。
5. 不正な回答は採点せず、質問画面に戻して修正を促す。
6. 余分な回答キーは無視せず、内部エラーとして記録・テスト対象にする。ユーザー入力を信頼しない。

## 4. 採点処理
詳細は`07_diagnosis_logic_design.md`が正本。採点関数は副作用のない純粋関数とし、同一入力で同一結果を返す。順位は丸め前のスコアで決定し、同点時は固定順R→I→A→S→E→Cを使用する。

## 5. エラー処理
| ケース | 処理 |
|---|---|
| 未回答質問 | 採点しない。未回答位置へ誘導 |
| 不正なQuestionId/値 | 採点を中断し、開発時はエラーを検出 |
| 質問定義の重複ID | ビルド/テストで失敗させる |
| 6タイプの定義欠落 | ビルド/テストで失敗させる |
| 結果状態なしで結果画面アクセス | トップまたは診断開始画面へ誘導 |
| PNG生成失敗 | エラーを表示し、結果画面・テキスト共有手段を維持 |
| Web Share API非対応 | PNG保存・テキストコピーを提示 |
| 画像素材読み込み失敗 | 代替テキスト/プレースホルダーで画面全体を破綻させない |

## 6. 状態管理（sessionStorage採用・ユーザー決定）
- 診断途中の回答と現在の質問位置を`sessionStorage`へ一時保存する。
- 保存キーはアプリ専用の固定キー`riasec-diagnosis-session-v2`とし、データに`schemaVersion`（2）と`questionBankVersion`を含める（2026-12-09 QBank-0.2で改訂）。旧キー`riasec-diagnosis-session-v1`は読み込み時とクリア時に削除する。ページ番号は`currentQuestionIndex`から算出する（6問×6ページ、`18` §5）。
- 同一タブ内の再読み込みでは復元する。別ブラウザー・別端末・別タブへの同期は行わない。
- 保存対象は質問ID・回答値・現在位置・更新時刻のみ。氏名等の個人情報は保存しない。
- 全36問の回答完了後、結果計算が完了したら回答ドラフトを削除する。
- 「最初からやり直す」操作時も保存データを削除する。
- 不正なJSON、未知のschemaVersion、現行と異なるquestionBankVersion（同じIDでも別の質問のため）、質問定義と不整合なID、範囲外回答を検出した場合は保存データを破棄し、新規診断を開始する。
- localStorageやサーバー保存は行わない。
- sessionStorage保存失敗時はメモリー上で診断を継続し、再読み込みで復元できない可能性を利用者に表示する。

## 7. 結果モデルの不変条件
- 6コードすべてが存在する。
- 各スコアは承認された範囲内。
- ランキングはスコア降順。
- 同点ルールは`07_diagnosis_logic_design.md`に従う。
- `primaryType`はランキング先頭と一致する。
- `secondaryType`は同点タイブレーク後のランキング2位と一致する。タイブレーク規則は`07_diagnosis_logic_design.md`に従う。
- `algorithmVersion`を保持し、質問・計算ロジック変更時に更新する。
- 同点時の並び順は`07_diagnosis_logic_design.md`の固定順序R→I→A→S→E→Cを使用する。

## 8. ロギング
MVPでは診断回答・結果をログに出さない。ビルド・実行エラーに関するログを追加する場合も回答内容、結果、個人情報を含めない。アクセス解析は承認済みのApplication Insightsに限定する。診断回答・スコア・2文字コードをログ/テレメトリに含めない。

## 9. 変更影響
質問・尺度変更: `01`, `03`, `04`, `07`, `10`, `11`, `12`を確認。結果カード変更: `03`, `08`, `10`, `13`を確認。API/DB導入: `01`, `02`, `04`, `05`, `06`, `09`, `10`, `11`, `12`を更新。
