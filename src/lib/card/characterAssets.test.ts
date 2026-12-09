import { describe, expect, it } from "vitest";
import { existsSync, readFileSync } from "node:fs";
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

  it("keeps both reference images and derives A from the four-legged cat", () => {
    expect(existsSync("assets/characters/reference/riasec-six-characters-provisional.png")).toBe(true);
    expect(existsSync("assets/characters/reference/riasec-six-characters-four-legged-cat.png")).toBe(true);
    const script = readFileSync("scripts/extract_characters.mjs", "utf8");
    expect(script).toMatch(/code: "A", src: FOUR_LEGGED_CAT/);
  });
});
