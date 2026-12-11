import { describe, expect, it } from "vitest";
import { existsSync, readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { inflateSync } from "node:zlib";
import type { TypeCode } from "../../content/types";
import { characterImagePath } from "./layout";

const TYPE_CODES: TypeCode[] = ["R", "I", "A", "S", "E", "C"];
const SQUARE = 800;
const BASELINE = 600; // scripts/extract_characters.mjs の SQUARE_BASELINE

// 8bit RGBA（colorType 6）・非インターレースのPNGを画素列へ復号する（検査専用の最小実装）。
function decodePng(path: string) {
  const buf = readFileSync(path);
  expect(buf.subarray(1, 4).toString("latin1")).toBe("PNG");
  const width = buf.readUInt32BE(16);
  const height = buf.readUInt32BE(20);
  const bitDepth = buf[24];
  const colorType = buf[25];
  const interlace = buf[28];
  const idat: Buffer[] = [];
  for (let p = 8; p < buf.length; ) {
    const len = buf.readUInt32BE(p);
    if (buf.subarray(p + 4, p + 8).toString("latin1") === "IDAT") idat.push(buf.subarray(p + 8, p + 8 + len));
    p += 12 + len;
  }
  if (bitDepth !== 8 || colorType !== 6 || interlace !== 0) return { width, height, bitDepth, colorType, pixels: null };
  const raw = inflateSync(Buffer.concat(idat));
  const stride = width * 4;
  const out = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const f = raw[y * (stride + 1)];
    const row = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
    for (let x = 0; x < stride; x++) {
      const a = x >= 4 ? out[y * stride + x - 4] : 0;
      const b = y > 0 ? out[(y - 1) * stride + x] : 0;
      const c = x >= 4 && y > 0 ? out[(y - 1) * stride + x - 4] : 0;
      let v = row[x];
      if (f === 1) v += a;
      else if (f === 2) v += b;
      else if (f === 3) v += (a + b) >> 1;
      else if (f === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
        v += pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
      }
      out[y * stride + x] = v & 0xff;
    }
  }
  return { width, height, bitDepth, colorType, pixels: out };
}

function sha256(path: string) {
  return createHash("sha256").update(readFileSync(path)).digest("hex");
}

// 保持すべき原本（基準画像）と切り出し原寸。T-035では変更しない。
const ORIGINALS: Record<string, string> = {
  "assets/characters/reference/riasec-six-characters-provisional.png": "67055ddb39b462ff44d6382081ae6aab5d2b17905cc776afcec745cbd3e0700d",
  "assets/characters/reference/riasec-six-characters-four-legged-cat.png": "0d92896aba657c14a7fd7a7321d4db7dab185ab8c13133203e6ba73448541643",
  "assets/characters/reference/riasec-cat-color-corrected-reference.png": "cd5ab4e2493e5713dec4a4dc39a943f56239c1c91345c44840bd04fbf03424f4",
  "assets/characters/source/R/riasec-r-cutout.png": "531e439dc58807843203cf7a82dd437689286703fa373876077f15da15acf7e8",
  "assets/characters/source/I/riasec-i-cutout.png": "42eb6493283cb8ef2283db3b0a4892a059b4859f42fc266f3fc8f0c4f703ee85",
  "assets/characters/source/A/riasec-a-cutout.png": "fee4e0f642691bf9f099ad5d415270ebb276600ad96ca9a77207aa61b6bc4f49",
  "assets/characters/source/S/riasec-s-cutout.png": "a8c17278eb62ad8af1093280fc25635efb77fb870bfe03ea0615973fa5b3f181",
  "assets/characters/source/E/riasec-e-cutout.png": "4c78bd5c75b123f96948502037a1f0b43837bc7213e2928f24a27fa2f7933ca1",
  "assets/characters/source/C/riasec-c-cutout.png": "86490e520065f3fbbd18f389b6dcb32d9bffdcd02566fb385c596809c3a5f55f",
};

// 置き換え済みの旧表示用PNG（T-021〜T-033の長辺800px以内・非正方形版）。表示素材へ再混入させない。
const SUPERSEDED_PRIMARY = [
  "1699e1a3b849e15d4b6bc20f655e2759db2c1ea7e2fdb7634a67e49e212282ef",
  "a2978e5a18f15dac4b7b8935f2ec2e690774a1c77c39e1d2b9d92bbb1e656404",
  "3a307ce16de299cc17d951839644334180a4bcd2849c67572b12413b9428d57a",
  "b1f1e7cb376fadccdaa4903cbd689059c96ecb697a9eba4c4ce8cb59a2824cde",
  "932ec0d1abb32b8a32e61a33e9a0071aa066131c036607e24e2532c76655639d",
  "71a259e14258d6214db2ad2d520ff9025014211f5cc543fefa8ec387b492976a",
];

describe("character image assets（docs/18 §8、T-035の800×800正方形規格）", () => {
  it.each(TYPE_CODES)("%s 表示用PNGは800×800の透過RGBAで、切り出しを原寸のまま共通基準線へ配置している", (code) => {
    const lc = code.toLowerCase();
    const png = decodePng(`public${characterImagePath(code)}`);
    expect(png.colorType).toBe(6);
    expect(png.bitDepth).toBe(8);
    expect([png.width, png.height]).toEqual([SQUARE, SQUARE]);
    const cut = decodePng(`assets/characters/source/${code}/riasec-${lc}-cutout.png`);
    expect(cut.pixels, "cutout").not.toBeNull();
    expect(png.pixels).not.toBeNull();
    const px = png.pixels!;
    const left = Math.round((SQUARE - cut.width) / 2);
    const top = BASELINE - cut.height;
    let mismatches = 0;
    let outsideOpaque = 0;
    for (let y = 0; y < SQUARE; y++) {
      for (let x = 0; x < SQUARE; x++) {
        const i = (y * SQUARE + x) * 4;
        const cx = x - left, cy = y - top;
        if (cx >= 0 && cy >= 0 && cx < cut.width && cy < cut.height) {
          const j = (cy * cut.width + cx) * 4;
          const ca = cut.pixels![j + 3];
          // 透明画素は色値を問わない。不透明・半透明画素は色とアルファが完全一致（拡大縮小・色変更なし）
          if (ca === 0 ? px[i + 3] !== 0 : px.compare(cut.pixels!, j, j + 4, i, i + 4) !== 0) mismatches++;
        } else if (px[i + 3] !== 0) outsideOpaque++;
      }
    }
    expect(mismatches, `${code} pixels differ from cutout`).toBe(0);
    expect(outsideOpaque, `${code} non-transparent pixels outside the cutout`).toBe(0);
    // 四隅は透明（背景を持たない）
    for (const i of [0, SQUARE - 1, SQUARE * (SQUARE - 1), SQUARE * SQUARE - 1]) expect(px[i * 4 + 3]).toBe(0);
  });

  it("6体の切り出しは同じ縮尺のまま正方形に収まる（足元の基準線を共有し、拡大縮小不要）", () => {
    for (const code of TYPE_CODES) {
      const cut = decodePng(`assets/characters/source/${code}/riasec-${code.toLowerCase()}-cutout.png`);
      expect(cut.width, code).toBeLessThanOrEqual(SQUARE);
      expect(cut.height, code).toBeLessThanOrEqual(BASELINE);
    }
  });

  it("原本（基準画像・切り出し原寸）を変更していない", () => {
    for (const [path, hash] of Object.entries(ORIGINALS)) expect(sha256(path), path).toBe(hash);
  });

  it("置き換え前の旧表示用PNG・旧矩形クロップを表示素材として残さない", () => {
    for (const code of TYPE_CODES) {
      expect(SUPERSEDED_PRIMARY).not.toContain(sha256(`public${characterImagePath(code)}`));
      expect(existsSync(`assets/characters/source/${code}/riasec-${code.toLowerCase()}-crop.png`)).toBe(false);
    }
    expect(existsSync("scripts/crop_characters.mjs")).toBe(false);
  });

  it("AはT-033の利用者指定の基準画像から派生する", () => {
    const script = readFileSync("scripts/extract_characters.mjs", "utf8");
    expect(script).toMatch(/code: "A", src: COLOR_CORRECTED_CAT/);
    expect(script).toMatch(/const SQUARE = 800;/);
    expect(script).toMatch(/const SQUARE_BASELINE = 600;/);
  });
});
