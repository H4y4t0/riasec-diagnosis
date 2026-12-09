// 全ページ共通のOGP画像（1200×630、6体＋サービス名）を生成する（docs/18 §7、T-024）。
// 結果別OGPは作らない（結果コード・スコアを含めない）。素材は public/images/characters の派生PNGのみ。
// 出力: public/images/ogp.png
import sharp from "sharp";

const W = 1200;
const H = 630;
const CODES = ["r", "i", "a", "s", "e", "c"];
const COLORS = ["#4E6496", "#7B5A9E", "#D9665E", "#6E8F55", "#E08A2E", "#3F8F8C"]; // types.ts の base 色（R,I,A,S,E,C）
const CELL = 180;
const GAP = 16;
const total = CODES.length * CELL + (CODES.length - 1) * GAP;
const left0 = Math.round((W - total) / 2);
const top0 = 330;

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}">
<rect width="${W}" height="${H}" fill="#fcfbf8"/>
${COLORS.map((c, i) => `<rect x="${Math.round((W / 6) * i)}" y="0" width="${Math.ceil(W / 6)}" height="18" fill="${c}"/>`).join("")}
<text x="${W / 2}" y="160" text-anchor="middle" font-family="Yu Gothic, Meiryo, Noto Sans CJK JP, sans-serif" font-size="92" font-weight="700" fill="#1d2939">RIASEC診断</text>
<text x="${W / 2}" y="235" text-anchor="middle" font-family="Yu Gothic, Meiryo, Noto Sans CJK JP, sans-serif" font-size="36" fill="#475467">36問で、あなたの興味の傾向をのぞいてみよう</text>
</svg>`;

const layers = [];
for (let i = 0; i < CODES.length; i++) {
  const c = CODES[i];
  const buf = await sharp(`public/images/characters/${c}/riasec-${c}-primary.png`)
    .resize({ width: CELL, height: CELL + 40, fit: "inside" })
    .toBuffer();
  const m = await sharp(buf).metadata();
  layers.push({ input: buf, left: left0 + i * (CELL + GAP) + Math.round((CELL - m.width) / 2), top: top0 + (CELL + 40 - m.height) });
}
await sharp(Buffer.from(svg)).composite(layers).png({ compressionLevel: 9 }).toFile("public/images/ogp.png");
const meta = await sharp("public/images/ogp.png").metadata();
console.log(`ogp.png ${meta.width}x${meta.height}`);
