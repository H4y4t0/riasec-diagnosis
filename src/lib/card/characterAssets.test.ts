import { describe, expect, it } from "vitest";
import { existsSync, readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { inflateSync } from "node:zlib";
import type { TypeCode } from "../../content/types";
import { characterImagePath } from "./layout";

const TYPE_CODES: TypeCode[] = ["R", "I", "A", "S", "E", "C"];

// docs/18 §8（T-021）: 6体は透過PNG・長辺800px以内。旧Aを含む矩形クロップ素材は残さない。
function readPng(path: string) {
  const buf = readFileSync(path);
  expect(buf.subarray(1, 4).toString("latin1")).toBe("PNG");
  const width = buf.readUInt32BE(16);
  const height = buf.readUInt32BE(20);
  const bitDepth = buf[24];
  const colorType = buf[25];
  const idat: Buffer[] = [];
  for (let p = 8; p < buf.length; ) {
    const len = buf.readUInt32BE(p);
    if (buf.subarray(p + 4, p + 8).toString("latin1") === "IDAT") idat.push(buf.subarray(p + 8, p + 8 + len));
    p += 12 + len;
  }
  // 1行目先頭の画素は、どのフィルタでも生の値と一致する（左・上の参照値が0のため）
  const raw = inflateSync(Buffer.concat(idat));
  const topLeftAlpha = raw[1 + 3];
  return { width, height, bitDepth, colorType, topLeftAlpha };
}

function sha256(path: string) {
  return createHash("sha256").update(readFileSync(path)).digest("hex");
}

describe("character image assets", () => {
  it.each(TYPE_CODES)("%s primary image is a transparent RGBA PNG within 800px", (code) => {
    const png = readPng(`public${characterImagePath(code)}`);
    expect(png.colorType).toBe(6);
    expect(png.bitDepth).toBe(8);
    expect(Math.max(png.width, png.height)).toBeLessThanOrEqual(800);
    expect(png.topLeftAlpha).toBe(0);
  });

  it("does not keep the superseded rectangular crops (including the old A cat)", () => {
    for (const code of TYPE_CODES) {
      expect(existsSync(`assets/characters/source/${code}/riasec-${code.toLowerCase()}-crop.png`)).toBe(false);
    }
    expect(existsSync("scripts/crop_characters.mjs")).toBe(false);
  });

  it("keeps every reference image and derives A from the user-specified color-corrected cat (T-033)", () => {
    expect(existsSync("assets/characters/reference/riasec-six-characters-provisional.png")).toBe(true);
    expect(existsSync("assets/characters/reference/riasec-six-characters-four-legged-cat.png")).toBe(true);
    // 利用者提供の原本をそのまま保管している（再生成・色調補正していない）
    expect(sha256("assets/characters/reference/riasec-cat-color-corrected-reference.png")).toBe(
      "cd5ab4e2493e5713dec4a4dc39a943f56239c1c91345c44840bd04fbf03424f4",
    );
    const script = readFileSync("scripts/extract_characters.mjs", "utf8");
    expect(script).toMatch(/code: "A", src: COLOR_CORRECTED_CAT/);
  });

  // T-033: 猫の差し替えで他の5体は一切変更しない（T-021で生成した表示用PNGのまま）
  it.each([
    ["R", "1699e1a3b849e15d4b6bc20f655e2759db2c1ea7e2fdb7634a67e49e212282ef"],
    ["I", "a2978e5a18f15dac4b7b8935f2ec2e690774a1c77c39e1d2b9d92bbb1e656404"],
    ["S", "3a307ce16de299cc17d951839644334180a4bcd2849c67572b12413b9428d57a"],
    ["E", "b1f1e7cb376fadccdaa4903cbd689059c96ecb697a9eba4c4ce8cb59a2824cde"],
    ["C", "932ec0d1abb32b8a32e61a33e9a0071aa066131c036607e24e2532c76655639d"],
  ] as const)("%s primary image is unchanged", (code, hash) => {
    expect(sha256(`public${characterImagePath(code)}`)).toBe(hash);
  });
});
