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
    expect(Object.keys(m).sort()).toEqual(["code", "primary", "rows", "secondary", "showScores", "tagline", "tieInTopTwo", "title"]);
    expect(cardFileName(result({ A: 5, S: 4 }))).toBe("riasec-result-AS.png");
  });
  it("6体すべての個別素材が存在する", () => {
    for (const c of ["R", "I", "A", "S", "E", "C"] as const) {
      expect(existsSync(`public${characterImagePath(c)}`)).toBe(true);
    }
  });
});

import { CARD_BOTTOM_MARGIN, computeCardLayout, shareUrl } from "./layout";

describe("card layout geometry (docs/18 §7)", () => {
  it.each([false, true])("下端に最低48pxの余白を残す（showScores=%s、同点あり/なし、縦長画像）", (showScores) => {
    for (const tie of [false, true]) {
      for (const imageAspect of [0.8, 1, 1.4]) {
        const L = computeCardLayout({ showScores, tie, imageAspect });
        expect(L.contentBottom).toBeLessThanOrEqual(L.noteY - 30);
        expect(L.noteY).toBeLessThanOrEqual(CARD_HEIGHT - CARD_BOTTOM_MARGIN);
        expect(L.scoresTop === null).toBe(!showScores);
      }
    }
  });
  it("スコアは既定で載せない", () => {
    expect(buildCardModel(result({ A: 5, S: 4 })).showScores).toBe(false);
    expect(buildCardModel(result({ A: 5, S: 4 }), true).showScores).toBe(true);
  });
  it("モデルに結果名・ひと言が入る", () => {
    const m = buildCardModel(result({ A: 5, S: 4 }));
    expect(m.title.length).toBeGreaterThan(0);
    expect(m.tagline.length).toBeGreaterThan(0);
  });
  it("共有URLはトップページのみで結果コード・スコアを含まない", () => {
    expect(shareUrl("https://example.test")).toBe("https://example.test/");
    expect(shareUrl("https://example.test")).not.toMatch(/[?#]/);
  });
});
