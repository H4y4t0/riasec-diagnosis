// 基準画像から6体を背景透過PNGとして切り出す派生素材生成スクリプト（docs/18 §8、T-021）。
// 造形・色・輪郭線は変更しない。背景・足元の影・効果線・ラベル文字だけを透明にする。
// 方式: 各キャラクターの範囲で、外周（と元画像で透明な画素）から「輪郭線ではない画素」をたどって
// 塗りつぶし（flood fill）、届いた画素を背景とする。輪郭線は閉じているため、内側（塗り・顔・小物）は残る。
// 元画像が透過情報を持つ場合（Aの新基準画像）は、残した画素の元のアルファ値を保つ（縁の半透明を維持）。
// 原本は読み取り専用。出力:
//   assets/characters/source/{X}/riasec-{x}-cutout.png   原寸の透過PNG（作業用）
//   public/images/characters/{x}/riasec-{x}-primary.png  800×800pxの正方形透過PNG（表示用。T-035）
//     切り出し結果を拡大・縮小・変形・トリミングせず（原寸1:1、画素は切り出しと同一）、正方形キャンバスへ配置する。
//     6体とも同じ基準画像の同じ縮尺のため、原寸配置で視覚的な大きさが揃う。足元（切り出しの下端）を共通の基準線
//     SQUARE_BASELINE に合わせ、横方向は外接矩形の中央をキャンバス中央に合わせる。
// PREVIEW_DIR を指定すると、確認用に色付き背景へ重ねた画像をそこへ出力する（リポジトリ外を指定する）。
import sharp from "sharp";
import { mkdirSync } from "node:fs";

const PROVISIONAL = "assets/characters/reference/riasec-six-characters-provisional.png";
// A（ネコ）の基準画像の履歴: provisional → four-legged-cat（T-021）→ color-corrected（T-033、利用者指定）。旧基準は削除しない。
// 旧A基準（T-021）: assets/characters/reference/riasec-six-characters-four-legged-cat.png（保持）
const COLOR_CORRECTED_CAT = "assets/characters/reference/riasec-cat-color-corrected-reference.png";

// box: [left, top, width, height]（ラベル文字を含まない範囲）
// barrier（塗りつぶしを止める画素）:
//   lightBg = 白に近い淡い画素（相対輝度 minLum 以上かつ彩度 maxChroma 以下）以外すべて。白背景の基準画像用。
//             色の付いた輪郭線・塗り・効果線で止まる。効果線は本体とつながらない部品として後で消す。
//   color   = 色 rgb との距離が max 未満（輪郭線）。透過背景の基準画像用。影や効果線もたどって消える。
// keepEdgeFringe: 透過済みの基準画像で、本体に接する半透明（アルファ1〜199）の縁画素を元のまま残す（輪郭線のアンチエイリアスを保つ。T-033）
// keepSeeds: 本体とつながっていないが残す小物（例: フクロウの電球）の点（原寸座標）
const LIGHT_BG = { mode: "lightBg", minLum: 0.62, maxChroma: 48 };
const CHARACTERS = [
  { code: "R", src: PROVISIONAL, box: [0, 0, 535, 418], barrier: LIGHT_BG, keepSeeds: [] },
  { code: "I", src: PROVISIONAL, box: [535, 0, 475, 428], barrier: LIGHT_BG, keepSeeds: [] },
  // T-033: 利用者指定の新基準画像（6体シート、透過）からAだけを使う。輪郭線の色は新画像の実測値（色調は変更しない）。
  { code: "A", src: COLOR_CORRECTED_CAT, box: [1010, 0, 526, 430], barrier: { mode: "color", rgb: [140, 82, 82], max: 48 }, keepSeeds: [], keepEdgeFringe: true },
  { code: "S", src: PROVISIONAL, box: [0, 520, 490, 392], barrier: LIGHT_BG, keepSeeds: [] },
  { code: "E", src: PROVISIONAL, box: [490, 520, 515, 392], barrier: LIGHT_BG, keepSeeds: [] },
  { code: "C", src: PROVISIONAL, box: [1005, 520, 531, 392], barrier: LIGHT_BG, keepSeeds: [] },
];
const TRANSPARENT_ALPHA = 128; // 元画像でこれ未満のアルファは背景
const FRINGE_MAX_ALPHA = 200; // 縁として残す半透明画素のアルファ上限。Aの床の影は不透明（10%点253）なので含まれない
const FRINGE_RINGS = 3; // keepEdgeFringe で本体から外側へ残す半透明の縁の最大幅（px）
const MIN_ISLAND = 200; // keepSeeds で残す小物の最小画素数
const SQUARE = 800; // 表示用PNGの正方形キャンバス（T-035）
const SQUARE_BASELINE = 600; // 足元（切り出しの下端）を揃える基準線のy座標
const PAD = 8;

function relLum(r, g, b) {
  const f = (c) => { c /= 255; return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4; };
  return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
}
function makeIsBarrier(o) {
  if (o.mode === "lightBg") return (r, g, b) => !(relLum(r, g, b) >= o.minLum && Math.max(r, g, b) - Math.min(r, g, b) <= o.maxChroma);
  const [R, G, B] = o.rgb;
  return (r, g, b) => Math.hypot(r - R, g - G, b - B) < o.max;
}

function floodFill(w, h, startList, canEnter, mark) {
  const stack = [];
  for (const i of startList) if (!mark[i] && canEnter(i)) { mark[i] = 1; stack.push(i); }
  while (stack.length) {
    const i = stack.pop();
    const x = i % w, y = (i - x) / w;
    const n = [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1];
    for (const j of n) if (j >= 0 && !mark[j] && canEnter(j)) { mark[j] = 1; stack.push(j); }
  }
}

async function extract(ch) {
  const [left, top, w, h] = ch.box;
  const { data } = await sharp(ch.src).ensureAlpha().extract({ left, top, width: w, height: h }).raw().toBuffer({ resolveWithObject: true });
  const N = w * h;
  const isBarrier = makeIsBarrier(ch.barrier);
  const transparent = new Uint8Array(N);
  const outline = new Uint8Array(N);
  for (let i = 0; i < N; i++) {
    transparent[i] = data[i * 4 + 3] < TRANSPARENT_ALPHA ? 1 : 0;
    outline[i] = !transparent[i] && isBarrier(data[i * 4], data[i * 4 + 1], data[i * 4 + 2]) ? 1 : 0;
  }

  // 1) 外周と透明画素から、barrier 以外をたどって背景にする
  const bg = new Uint8Array(N);
  const starts = [];
  for (let x = 0; x < w; x++) starts.push(x, (h - 1) * w + x);
  for (let y = 0; y < h; y++) starts.push(y * w, y * w + w - 1);
  for (let i = 0; i < N; i++) if (transparent[i]) starts.push(i);
  floodFill(w, h, starts, (i) => !outline[i], bg);

  // 2) 本体（最大の連結部分）と keepSeeds を含む部分だけを残し、効果線などの離れた部品を背景にする
  const comp = new Int32Array(N).fill(-1);
  const sizes = [];
  for (let i = 0; i < N; i++) {
    if (bg[i] || comp[i] >= 0) continue;
    const id = sizes.length;
    const m = new Uint8Array(N);
    floodFill(w, h, [i], (j) => !bg[j], m);
    let n = 0;
    for (let j = 0; j < N; j++) if (m[j]) { comp[j] = id; n++; }
    sizes.push(n);
  }
  const keep = new Set();
  if (sizes.length) keep.add(sizes.indexOf(Math.max(...sizes)));
  for (const [sx, sy] of ch.keepSeeds) {
    const id = comp[(sy - top) * w + (sx - left)];
    if (id >= 0 && sizes[id] >= MIN_ISLAND) keep.add(id); else throw new Error(`${ch.code}: keepSeed ${sx},${sy} is not on a kept part`);
  }
  for (let i = 0; i < N; i++) if (!bg[i] && !keep.has(comp[i])) bg[i] = 1;
  if (ch.keepEdgeFringe) for (let ring = 0; ring < FRINGE_RINGS; ring++) {
    const fringe = [];
    for (let i = 0; i < N; i++) {
      const a = data[i * 4 + 3];
      if (!bg[i] || a === 0 || a >= FRINGE_MAX_ALPHA) continue;
      const x = i % w, y = (i - x) / w;
      let touches = false;
      for (let dy = -1; dy <= 1 && !touches; dy++) for (let dx = -1; dx <= 1; dx++) {
        const nx = x + dx, ny = y + dy;
        if (nx >= 0 && ny >= 0 && nx < w && ny < h && !bg[ny * w + nx]) { touches = true; break; }
      }
      if (touches) fringe.push(i);
    }
    for (const i of fringe) bg[i] = 0;
  }

  // 3) 背景を透明にし、前景の外接矩形で切り詰める（前景は元のアルファを保つ）
  const rgba = Buffer.from(data);
  let minX = w, minY = h, maxX = -1, maxY = -1;
  for (let i = 0; i < N; i++) {
    if (bg[i]) { rgba[i * 4 + 3] = 0; continue; }
    const x = i % w, y = (i - x) / w;
    minX = Math.min(minX, x); maxX = Math.max(maxX, x); minY = Math.min(minY, y); maxY = Math.max(maxY, y);
  }
  const cx = Math.max(0, minX - PAD), cy = Math.max(0, minY - PAD);
  const cw = Math.min(w, maxX + PAD + 1) - cx, chh = Math.min(h, maxY + PAD + 1) - cy;
  return sharp(rgba, { raw: { width: w, height: h, channels: 4 } }).extract({ left: cx, top: cy, width: cw, height: chh });
}

const previewDir = process.env.PREVIEW_DIR;
// ONLY=A のように指定すると、そのコードだけを再生成する（他のキャラクターの派生画像に触れない。T-033）。
const only = (process.env.ONLY ?? "").split(",").map((c) => c.trim().toUpperCase()).filter(Boolean);
for (const ch of CHARACTERS.filter((c) => only.length === 0 || only.includes(c.code))) {
  const lc = ch.code.toLowerCase();
  const srcDir = `assets/characters/source/${ch.code}`;
  const pubDir = `public/images/characters/${lc}`;
  mkdirSync(srcDir, { recursive: true });
  mkdirSync(pubDir, { recursive: true });
  const png = await (await extract(ch)).png({ compressionLevel: 9 }).toBuffer();
  await sharp(png).toFile(`${srcDir}/riasec-${lc}-cutout.png`);
  const meta = await sharp(png).metadata();
  if (meta.width > SQUARE || meta.height > SQUARE_BASELINE) throw new Error(`${ch.code}: cutout ${meta.width}x${meta.height} does not fit the square without scaling`);
  // 合成（composite）は半透明画素の色を丸めるため使わず、透明な余白を足す（extend）だけにする（画素を変えない）
  const left = Math.round((SQUARE - meta.width) / 2), top = SQUARE_BASELINE - meta.height;
  await sharp(png).extend({ left, right: SQUARE - meta.width - left, top, bottom: SQUARE - SQUARE_BASELINE, background: { r: 0, g: 0, b: 0, alpha: 0 } })
    .png({ compressionLevel: 9 }).toFile(`${pubDir}/riasec-${lc}-primary.png`);
  console.log(ch.code, `${meta.width}x${meta.height}`);
  if (previewDir) {
    mkdirSync(previewDir, { recursive: true });
    for (const [name, bgc] of [["dark", "#1f2a44"], ["paper", "#fbf8f3"], ["green", "#2e7d32"]]) {
      await sharp({ create: { width: meta.width, height: meta.height, channels: 4, background: bgc } })
        .composite([{ input: png }]).png().toFile(`${previewDir}/${lc}-${name}.png`);
    }
  }
}
