import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../../content/questions";
import { diagnose } from "../diagnosis/scoring";
import { CARD_HEIGHT, CARD_WIDTH, buildCardModel, cardFileName, characterImagePath } from "./layout";
import { existsSync } from "node:fs";

function result(values: Record<string, number>) {
  const o = diagnose(QUESTIONS, Object.fromEntries(QUESTIONS.map((q) => [q.id, values[q.typeCode] ?? 3])));
  if (!o.ok) throw new Error("fail");
  return o.result;
}

describe("card layout", () => {
  it("サイズは1080x1350", () => {
    expect([CARD_WIDTH, CARD_HEIGHT]).toEqual([1080, 1350]);
  });
  it("モデルは1位・2位・6行のみで個人情報や回答を含まない", () => {
    const m = buildCardModel(result({ A: 5, S: 4 }));
    expect(m.code).toBe("AS");
    expect(m.rows).toHaveLength(6);
    expect(Object.keys(m).sort()).toEqual(["code", "primary", "rows", "secondary", "tieInTopTwo"]);
    expect(cardFileName(result({ A: 5, S: 4 }))).toBe("riasec-result-AS.png");
  });
  it("6体すべての個別素材が存在する", () => {
    for (const c of ["R", "I", "A", "S", "E", "C"] as const) {
      expect(existsSync(`public${characterImagePath(c)}`)).toBe(true);
    }
  });
});
