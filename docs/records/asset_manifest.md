<!--
Project: RIASEC職業興味診断サイト
Version: 0.4.0-draft
Updated: 2026-12-07
Status: 初期設計案。確定事項・推奨事項・未確定事項を区別すること。
-->
# キャラクター素材台帳（初期）

- プロジェクト: RIASEC職業興味診断サイト（仮称）
- 文書バージョン: 0.4.0-draft
- 更新日: 2026-12-07
- 文書状態: 初期設計案
- 関連文書: `docs/README.md` を参照


| 素材名 | 用途候補 | 採用状態 | 権利/来歴 |
|---|---|---|---|
| RIASECどうぶつキャラクター大集合.png | 6体一覧 | 候補 | 未確認 |
| かわいいRIASEC動物チャート.png | タイプ紹介 | 候補 | 未確認 |
| RIASEC動物キャラクターシールシート.png | 個別素材/シール | 候補 | 未確認 |
| RIASEC動物キャラクター図鑑.png | タイプ説明 | 候補 | 未確認 |
| RIASEC六分類ちびキャラステッカー.png | 透過素材 | 候補 | 未確認 |
| レンチを握るオオカミと六角形キャラクター分類.png | R造形参考 | 候補 | 未確認 |

採用前に画像の実物・解像度・背景透過・個別切り出し可否・生成履歴・利用規約・権利者を確認する。


## M&Uブランドロゴ
| ファイル | 解像度 | 状態 | 注意 |
|---|---:|---|---|
| `assets/brand/MU_logo_original.png` | 380×256 | 原本・保持 | 提供された画像。編集・上書き禁止 |
| `assets/brand/MU_logo_upscale_candidate.png` | 1528×1029 | 高解像度化候補・未承認 | 元画像を参照して再描画した候補。完全な同一性は保証されないため、正式採用前に輪郭・比率・透明度をユーザーが確認する |

原本は必ず保持する。候補版を正式採用する場合も、ブランドマスターとしての承認記録を残す。

## 2026-12-07提示の暫定基準キャラクター画像
- ファイル: `assets/characters/reference/riasec-six-characters-provisional.png`
- 仕様: PNG / 1536×1024px / 約2.32MB / 不透明背景。
- 扱い: 6体集合の暫定基準原本。形状・表情・配色・小物・輪郭を変更しない。
- 個別管理: `assets/characters/source/{R,I,A,S,E,C}/` にタイプ別素材を個別に配置。
- 公開用派生素材は `public/images/characters/{r,i,a,s,e,c}/` にタイプ別管理する。
- M&Uロゴは法人識別用の別資産群として `assets/brand/` で管理し、RIASEC診断のサービス名と混同しない。


## 2026-12-07 追加確認

| 資産 | 実測/メタデータ | 扱い | 未確認事項 |
|---|---|---|---|
| `assets/characters/reference/riasec-six-characters-provisional.png` | 1536×1024px、PNG/RGBA、約2.32MB。PILで確認した埋め込みメタデータなし | ユーザー指定の暫定基準画像 | 元の生成サービス/機能/モデル/日付/入力素材/利用規約/商用利用条件 |
| `assets/brand/MU_logo_original.png` | 380×256px、PNG/RGBA、約56.8KB。XMPにAdobe Express Photos 6.11.11.0 (Windows)の保存履歴 | 原本・上書き禁止 | 元のデザイン作成者・制作経緯・入力素材・権利帰属（保存履歴は元データの生成方法を証明しない） |
| `assets/brand/MU_logo_upscale_candidate.png` | 1528×1029px、PNG/RGBA、約506KB | 高解像度化候補・正式採用未確定 | ユーザーによる形状確認・正式採用可否。原本を置き換えない |

キャラクター画像は内部メタデータがなく、ファイル名だけでAdobe Express Photosの利用や生成AI利用を断定できない。M&Uロゴ原本にはAdobe Express Photosでの保存履歴があるが、それだけでは元デザインの作成方法を証明しない。いずれも元の作成方法と入力素材の確認が必要。


## 2026-12-08 個別素材（T-009・暫定）
| ファイル | 元 | 加工 | 状態 |
|---|---|---|---|
| `assets/characters/source/{R,I,A,S,E,C}/riasec-{x}-crop.png` | `assets/characters/reference/riasec-six-characters-provisional.png` | `scripts/crop_characters.mjs`による矩形クロップのみ（ラベル文字除外） | 作業用・暫定 |
| `public/images/characters/{x}/riasec-{x}-primary.png` | 同上 | 上記と同一内容 | ローカル/プレビュー用。権利ゲートLC-006未解消のため公開不可（2026-12-10訂正: 画像の権利ゲートはLC-006。旧表記LC-001は誤り） |
背景は不透明のまま。原本は未変更。生成履歴・利用条件は未確認（B-001）。

## 2026-12-09 透過PNG化とAの差し替え（T-021・暫定）
| ファイル | 元 | 加工 | 状態 |
|---|---|---|---|
| `assets/characters/reference/riasec-six-characters-four-legged-cat.png` | 利用者提供「RIASECキャラクター図：四足の芸術猫.png」（1536×1024、PNG/RGBA、背景透過済み、約1.9MB） | なし（原本として保存・上書き禁止） | Aの新基準画像。生成方法・利用条件は未確認 |
| `assets/characters/source/{R,I,S,E,C}/riasec-{x}-cutout.png` | `riasec-six-characters-provisional.png` | `scripts/extract_characters.mjs`: 背景（白・淡い無彩色）・ラベル文字・離れた効果線を透明化、外接矩形で切り詰め | 作業用・暫定 |
| `assets/characters/source/A/riasec-a-cutout.png` | `riasec-six-characters-four-legged-cat.png` | 同スクリプト: 透明背景からたどれる影・効果線を透明化（輪郭線色で停止）、元のアルファを保持 | 作業用・暫定 |
| `public/images/characters/{x}/riasec-{x}-primary.png` | 上記cutout | 透過PNG、長辺800px以内（現状は原寸のまま、拡大なし） | ローカル/プレビュー用。LC-006未解消のため公開不可（2026-12-10訂正: 画像の権利ゲートはLC-006。旧表記LC-001は誤り） |

- 造形・色・輪郭線・頭身は変更していない（背景側の画素を透明にしただけ）。
- 2026-12-08の矩形クロップ（`riasec-{x}-crop.png`、旧Aの猫を含む）と`scripts/crop_characters.mjs`は削除した（Git履歴に残る）。テスト`src/lib/card/characterAssets.test.ts`で再混入を防ぐ。
- 既存の基準画像`riasec-six-characters-provisional.png`は未変更（旧Aの猫を含むが、派生素材には使わない）。

## OGP画像（T-024）
- `public/images/ogp.png`（1200×630）: `scripts/make_ogp.mjs`が6体の派生PNGとサービス名「RIASEC診断」を合成。キャラクターはLC-006未解消のため公開不可（ローカル/プレビュー用）。結果コード・スコアは含まない。
