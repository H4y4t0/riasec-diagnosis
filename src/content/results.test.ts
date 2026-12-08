import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { COMMON_NOTES, RESULT_CONTENT } from "./results";
import { TYPE_DEFINITIONS } from "./types";

const codes = TYPE_DEFINITIONS.map((t) => t.code);

describe("結果コンテンツ（docs/17との整合）", () => {
  it("同一タイプを除く30コードを過不足なく持つ", () => {
    const expected = codes.flatMap((a) => codes.filter((b) => b !== a).map((b) => `${a}${b}`));
    expect(Object.keys(RESULT_CONTENT).sort()).toEqual(expected.sort());
    expect(expected).toHaveLength(30);
  });
  it("全コードに必須項目があり、逆順コードは別の文言", () => {
    for (const [code, c] of Object.entries(RESULT_CONTENT)) {
      expect(c.title.length, code).toBeGreaterThan(0);
      expect(c.summary.length, code).toBeGreaterThan(0);
      expect(c.activities.length, code).toBeGreaterThan(0);
      const rev = RESULT_CONTENT[code[1] + code[0]];
      expect(rev.summary, code).not.toBe(c.summary);
    }
  });
  it("docs/17の名称・紹介と一致する", () => {
    const doc = readFileSync("docs/17_result_content.md", "utf-8").split("\r\n").join("\n");
    for (const [code, c] of Object.entries(RESULT_CONTENT)) {
      expect(doc, code).toContain(`#### ${code}\n- 名称: ${c.title}\n- 紹介: ${c.summary}`);
    }
    for (const n of COMMON_NOTES) expect(doc).toContain(n);
  });
  it("断定表現を含まない", () => {
    const all = JSON.stringify([RESULT_CONTENT, COMMON_NOTES]);
    for (const w of ["あなたは.*人です", "向いています", "適職", "才能があ"]) {
      expect(all).not.toMatch(new RegExp(w));
    }
  });
});
