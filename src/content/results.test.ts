import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { COMBO_CONTENT, COMMON_NOTES, RESULT_CONTENT, TYPE_CONTENT } from "./results";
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
  it("T-RESULT-001 全コードの5項目がすべて非空", () => {
    for (const [code, c] of Object.entries(RESULT_CONTENT)) {
      for (const f of [c.title, c.summary, c.tendency, c.questions]) expect(f.trim().length, code).toBeGreaterThan(0);
      expect(c.activities.length, code).toBeGreaterThan(0);
      c.activities.forEach((a) => expect(a.trim().length, code).toBeGreaterThan(0));
    }
  });
  it("T-RESULT-002 docs/17の5項目（名称・紹介・興味の傾向・活動例・問い）と一致する", () => {
    const doc = readFileSync("docs/17_result_content.md", "utf-8").split("\r\n").join("\n");
    for (const [code, c] of Object.entries(RESULT_CONTENT)) {
      const block = `#### ${code}\n- 名称: ${c.title}\n- 紹介: ${c.summary}\n- 興味の傾向: ${c.tendency}\n- 活動例: ${c.activities.join("／")}\n- 問い: ${c.questions}`;
      expect(doc, code).toContain(block);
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

describe("タイプ別結果文（docs/17 §2Aとの整合）", () => {
  const doc = readFileSync("docs/17_result_content.md", "utf-8").split("\r\n").join("\n");
  it("6タイプすべてに全項目があり、docs/17と一致する", () => {
    expect(Object.keys(TYPE_CONTENT).sort()).toEqual([...codes].sort());
    for (const [code, c] of Object.entries(TYPE_CONTENT)) {
      expect(c.features, code).toHaveLength(3);
      expect(c.values, code).toHaveLength(3);
      for (const f of [...c.features, ...c.values, c.strength, c.stress]) expect(f.trim().length, code).toBeGreaterThan(0);
      const block = `##### ${code}\n- 特徴: ${c.features.join("／")}\n- 価値観: ${c.values.join("／")}\n- 強み: ${c.strength}\n- ストレス: ${c.stress}\n`;
      expect(doc, code).toContain(block);
    }
  });
  it("断定表現を含まない", () => {
    const all = JSON.stringify(TYPE_CONTENT);
    for (const w of ["あなたは.*人です", "向いています", "適職", "天職", "才能があ", "能力が高い"]) {
      expect(all).not.toMatch(new RegExp(w));
    }
  });
});
describe("組み合わせ別の新構成（docs/17 §3、T-022第2〜3弾）", () => {
  const doc = readFileSync("docs/17_result_content.md", "utf-8").split("\r\n").join("\n");
  it("R/I/A/Sが1位の20コードを持ち、docs/17と一致する", () => {
    const expected = ["R", "I", "A", "S"].flatMap((a) => codes.filter((b) => b !== a).map((b) => `${a}${b}`));
    expect(Object.keys(COMBO_CONTENT).sort()).toEqual(expected.sort());
    for (const [code, c] of Object.entries(COMBO_CONTENT)) {
      expect(c.examples, code).toHaveLength(3);
      expect(c.environments, code).toHaveLength(3);
      expect(c.careerHints, code).toHaveLength(3);
      for (const f of [c.tagline, c.body, c.secondStrength, ...c.examples, ...c.environments, ...c.careerHints]) {
        expect(f.trim().length, code).toBeGreaterThan(0);
      }
      const block = `- ひと言: ${c.tagline}
- 組み合わせ: ${c.body}
- こんなことありませんか: ${c.examples.join("／")}
- 相性のよい環境: ${c.environments.join("／")}
- キャリアのヒント: ${c.careerHints.join("／")}
- 2位による強み: ${c.secondStrength}
`;
      expect(doc, code).toContain(block);
    }
  });
  it("断定表現を含まない", () => {
    const all = JSON.stringify(COMBO_CONTENT);
    for (const w of ["あなたは.*人です", "向いています", "適職", "天職", "才能があ", "能力が高い"]) {
      expect(all).not.toMatch(new RegExp(w));
    }
  });
});
