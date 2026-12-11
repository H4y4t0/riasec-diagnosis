import { describe, expect, it } from "vitest";
import { RESULT_CONTENT } from "./results";
import { TYPE_DEFINITIONS, comboName } from "./types";

describe("TYPE_DEFINITIONS", () => {
  it("has six types in R/I/A/S/E/C order with unique animals", () => {
    expect(TYPE_DEFINITIONS.map((t) => t.code).join("")).toBe("RIASEC");
    expect(new Set(TYPE_DEFINITIONS.map((t) => t.animal)).size).toBe(6);
  });
  it("T-035 利用者向けの表示名は名詞で、理論上の分類名とは別に持つ", () => {
    expect(TYPE_DEFINITIONS.map((t) => t.displayName)).toEqual(["実践家", "探究家", "表現者", "支援者", "推進者", "整理者"]);
    expect(TYPE_DEFINITIONS.map((t) => t.modifier)).toEqual(["実践型", "探究型", "表現型", "支援型", "推進型", "整理型"]);
    // 理論名（現実的など）は変更しない
    expect(TYPE_DEFINITIONS.map((t) => t.japanese)).toEqual(["現実的", "研究的", "芸術的", "社会的", "企業的", "慣習的"]);
    for (const t of TYPE_DEFINITIONS) {
      expect(t.displayName).not.toBe(t.japanese);
      expect(t.displayName).not.toMatch(/する$/);
    }
  });
  it("T-035 組み合わせ名は2位の要素を1位の名詞に添える", () => {
    expect(comboName("RI")).toBe("探究型の実践家");
    expect(comboName("IR")).toBe("実践型の探究家");
    expect(() => comboName("RR")).toThrow();
    expect(() => comboName("RX")).toThrow();
  });
  it("T-035 30コードの名称はすべて規則どおりで重複せず、動物名を含まない", () => {
    const names = Object.keys(RESULT_CONTENT).map((code) => {
      expect(RESULT_CONTENT[code].title, code).toBe(comboName(code));
      return RESULT_CONTENT[code].title;
    });
    expect(new Set(names).size).toBe(30);
    for (const n of names) for (const t of TYPE_DEFINITIONS) expect(n).not.toContain(t.animal);
  });
});
