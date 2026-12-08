// 基準画像から6体を矩形クロップする派生素材生成スクリプト（造形は変更しない）。
// 原本は読み取り専用。出力: assets/characters/source/{X}/riasec-{x}-crop.png と public/images/characters/{x}/riasec-{x}-primary.png
import sharp from "sharp";
import { mkdirSync } from "node:fs";

const SRC = "assets/characters/reference/riasec-six-characters-provisional.png";
// [code, left, top, width, height] ラベル文字を含まない範囲
const CELLS = [
  ["R", 0, 0, 535, 418],
  ["I", 535, 0, 475, 428],
  ["A", 1010, 0, 526, 418],
  ["S", 0, 520, 490, 392],
  ["E", 490, 520, 515, 392],
  ["C", 1005, 520, 531, 392],
];
for (const [code, left, top, width, height] of CELLS) {
  const lc = code.toLowerCase();
  const srcDir = `assets/characters/source/${code}`;
  const pubDir = `public/images/characters/${lc}`;
  mkdirSync(pubDir, { recursive: true });
  const base = sharp(SRC).extract({ left, top, width, height });
  await base.clone().png().toFile(`${srcDir}/riasec-${lc}-crop.png`);
  await base.clone().png({ compressionLevel: 9 }).toFile(`${pubDir}/riasec-${lc}-primary.png`);
  console.log(code, width, height);
}
