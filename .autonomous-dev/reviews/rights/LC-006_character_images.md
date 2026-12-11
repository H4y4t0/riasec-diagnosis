# LC-006 キャラクター画像の生成/編集経緯と商用利用条件

- 作業ID: T-037
- 記録日: 2026-12-11
- 最終状態: **CLOSED（2026-12-11、ChatGPT生成物の利用条件と生成経緯を確認し、利用者が商用利用を判断）**
- 重要: 第三者権利の非侵害を法的に保証されたという意味ではない。ChatGPTで生成したことを根拠に、著作権・商標権等の第三者の権利が絶対に存在しないとは断定しない。

## 1. 対象
| タイプ | キャラクター | 表示名 | 基準画像 | 表示用派生素材 |
|---|---|---|---|---|
| R | オオカミ | 実践家 | `assets/characters/reference/riasec-six-characters-provisional.png` | `public/images/characters/r/riasec-r-primary.png` |
| I | フクロウ | 探究家 | 同上 | `public/images/characters/i/riasec-i-primary.png` |
| A | ネコ | 表現者 | `assets/characters/reference/riasec-cat-color-corrected-reference.png`（T-033、現行） | `public/images/characters/a/riasec-a-primary.png` |
| S | イヌ | 支援者 | `riasec-six-characters-provisional.png` | `public/images/characters/s/riasec-s-primary.png` |
| E | ライオン | 推進者 | 同上 | `public/images/characters/e/riasec-e-primary.png` |
| C | リス | 整理者 | 同上 | `public/images/characters/c/riasec-c-primary.png` |

- 旧A基準`riasec-six-characters-four-legged-cat.png`（T-021）は保持のみ（表示素材には使っていない）。
- 使用箇所: トップ、診断開始画面、6タイプ紹介、結果画面、共有カード（Canvas）、OGP（`public/images/ogp.png`）。切り出し・透過・正方形配置の加工内容は`docs/records/asset_manifest.md`。

## 2. 記録事項
| 項目 | 内容 |
|---|---|
| 生成方法 | ChatGPTへのプロンプト入力による画像生成（利用者申告、2026-12-11） |
| 利用目的 | RIASEC診断サービスのキャラクター画像 |
| 利用方針 | Webサイト等での商用利用を予定 |
| 第三者素材の無断転用 | 利用者の認識では該当なし（第三者が制作した画像の転用ではなく、プロンプトから生成したもの） |
| OpenAI利用条件 | 適用法令の許す範囲で、利用者はInputの権利を保持し、Outputを所有する。OpenAIはOutputに関して有する権利（あれば）を利用者に譲渡する（§3） |
| 残存リスク | 類似生成物の存在可能性、第三者の権利との偶発的な抵触可能性（§4） |
| 最終判断 | 利用者が生成経緯を確認し、商用利用を前提として採用することを決定 |
| ステータス | CLOSED |

## 3. OpenAI利用条件（確認日 2026-12-11）
- 確認した規約: OpenAI Terms of Use（https://openai.com/policies/terms-of-use/ 。指示にあった https://platform.openai.com/terms-of-use/ の転送先。Published/Effective: January 1, 2026。ChatGPT等の個人向けサービスに適用）。
- 所有: "As between you and OpenAI, and to the extent permitted by applicable law, you (a) retain your ownership rights in Input and (b) own the Output." / "We hereby assign to you all our right, title, and interest, if any, in and to Output."
- 一意性: "output may not be unique and other users may receive similar output from our Services." 譲渡は他の利用者の出力には及ばない。
- 利用者の責任: "You are responsible for Content, including ensuring that it does not violate any applicable law or these Terms." / Inputに必要な権利・許諾を持つことを利用者が表明保証する。
- 商用利用: 規約本文に商用利用を明示的に許可・禁止する文言はない。禁止事項として、人が作成したと偽ること、OpenAIと競合するモデル開発への利用等がある。Service Terms・Sharing & Publication Policy・Usage Policiesは本記録では未参照。
- 記録上の整理: OpenAIの利用条件上、利用者は適用法令の許す範囲で生成Outputを所有する。一方で、生成物の一意性や第三者の権利非侵害が自動的に保証されるものではない。今回の画像は利用者がプロンプトを入力して生成したものであり、利用者はその生成経緯を確認したうえで、商用利用を前提として採用する判断を行った。

## 4. 生成物の確認（リポジトリ内の実ファイル）
- `riasec-six-characters-four-legged-cat.png`（旧A基準）: C2PAマニフェストを含み、署名者「OpenAI OpCo, LLC」、生成ソフト「ChatGPT」（gpt-image）、digitalSourceType「trainedAlgorithmicMedia」、作成日時2026-12-08T05:31Z の記載がある。利用者申告と整合する（バイト列から文字列を確認したのみで、C2PA署名の暗号学的な検証はしていない）。
- `riasec-six-characters-provisional.png`・`riasec-cat-color-corrected-reference.png`: 埋め込みメタデータなし（既存記録どおり）。生成経緯は利用者申告による。メタデータがないことは申告と矛盾しない。
- 既存記録にあった「ファイル名にAdobeExpressPhotosを含む」点は、保存・受け渡しに使ったアプリの名残と考えられ、ChatGPTで生成したとの申告と明らかには矛盾しない（断定はしない）。
- 残存リスク: 類似した生成物が他の利用者にも生成され得ること、学習データ等に由来して第三者の著作物・キャラクターに偶発的に似る可能性。既存キャラクターとの網羅的な類似調査は行っていない。

## 5. 利用者の判断（2026-12-11）
利用者は、キャラクター画像がChatGPTにプロンプトを入力して生成したものであり、第三者が制作した画像を無断で転用したものではなく、商用利用に問題はないと認識している。生成経緯とOpenAIの利用条件を確認したうえで、商用利用を前提として採用することを決定した。専門家確認や追加の利用者作業はクローズ条件にしない（利用者指示）。

- 公開: 本項目のCLOSEDだけでは公開しない。公開ゲートはLC-008・B-004〜B-006等が残るため閉じたまま。
