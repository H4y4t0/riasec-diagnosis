import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../../content/questions";
import type { TypeCode } from "../../content/types";
import { diagnose, scoreFromSum, TIE_BREAK_ORDER, validateDefinition } from "./scoring";

type Pattern = Partial<Record<TypeCode, number[]>> | number;

/** typeごとの6問へ値を割り当てる。数値指定は全問同値。 */
function build(p: Pattern, fill = 3): Record<string, number> {
  const a: Record<string, number> = {};
  const idx: Record<string, number> = {};
  for (const q of QUESTIONS) {
    const i = (idx[q.typeCode] = (idx[q.typeCode] ?? -1) + 1);
    a[q.id] = typeof p === "number" ? p : (p[q.typeCode]?.[i] ?? fill);
  }
  return a;
}
const six = (n: number) => [n, n, n, n, n, n];
function ok(answers: Record<string, unknown>) {
  const r = diagnose(QUESTIONS, answers);
  if (!r.ok) throw new Error(r.error);
  return r.result;
}

describe("scoring", () => {
  it("質問定義が妥当", () => expect(validateDefinition(QUESTIONS)).toBe(true));

  it("T-SCORE-001 全最小 → 全0、全タイプ同点", () => {
    const r = ok(build(1));
    for (const t of TIE_BREAK_ORDER) expect(r.scores[t]).toBe(0);
    expect(r.code).toBe("RI");
    expect(r.tieInTopTwo).toBe(true);
  });

  it("T-SCORE-002 全最大 → 全100", () => {
    const r = ok(build(5));
    for (const t of TIE_BREAK_ORDER) expect(r.scores[t]).toBe(100);
  });

  it("T-SCORE-003 1タイプだけ最大 → 対象が1位、同点なし", () => {
    const r = ok(build({ E: six(5) }, 1));
    expect(r.primaryType).toBe("E");
    expect(r.secondaryType).toBe("R"); // 残りは同点0 → 固定順で先頭R
    expect(r.code).toBe("ER");
    expect(r.ranking[0].tied).toBe(false);
    expect(r.tieInTopTwo).toBe(true); // 2位Rは同点
  });

  it("T-SCORE-004 全タイプ同パターン → 全同点、固定順", () => {
    const r = ok(build(4));
    expect(r.ranking.map((x) => x.code)).toEqual([...TIE_BREAK_ORDER]);
    expect(r.ranking.every((x) => x.tied)).toBe(true);
  });

  it("T-SCORE-005 未回答はエラー", () => {
    const a = build(3);
    delete a["Q-I-01"];
    expect(diagnose(QUESTIONS, a)).toEqual({ ok: false, error: "MISSING_ANSWER", questionId: "Q-I-01" });
  });

  it("T-SCORE-006 範囲外・非整数・非数値はエラー", () => {
    for (const bad of [0, 6, 2.5, NaN, "3", null]) {
      const a: Record<string, unknown> = build(3);
      a["Q-R-01"] = bad;
      expect(diagnose(QUESTIONS, a)).toMatchObject({ ok: false, error: "INVALID_VALUE" });
    }
  });

  it("T-SCORE-007 存在しない質問IDはエラー", () => {
    const a: Record<string, unknown> = build(3);
    a["Q-X-99"] = 3;
    expect(diagnose(QUESTIONS, a)).toMatchObject({ ok: false, error: "UNKNOWN_QUESTION_ID" });
  });

  it("T-SCORE-008 同一入力で同一結果（入力を変更しない）", () => {
    const a = build({ R: [5, 4, 3, 2, 1, 5], I: six(4) });
    const snapshot = JSON.stringify(a);
    expect(ok(a)).toEqual(ok(a));
    expect(JSON.stringify(a)).toBe(snapshot);
  });

  it("T-SCORE-009 同点は固定順 R>I>A>S>E>C でタイブレーク（R/I/A同点）", () => {
    // R/I/A は同点（合計29）。S/E/C は低得点
    const top = [5, 5, 5, 5, 5, 4];
    const r = ok(build({ R: top, I: top, A: top, S: [4, 4, 4, 4, 4, 3], E: six(3), C: six(2) }));
    expect(r.ranking.map((x) => x.code)).toEqual(["R", "I", "A", "S", "E", "C"]);
    expect(r.code).toBe("RI");
    expect(r.tieInTopTwo).toBe(true);
    expect(r.ranking[3].tied).toBe(false);
  });

  it("T-SCORE-009b 固定順より得点が優先される", () => {
    const r = ok(build({ C: six(5), S: six(4) }, 1));
    expect(r.code).toBe("CS");
    expect(r.tieInTopTwo).toBe(false);
  });

  it("T-SCORE-010 順位は整数合計（丸め前）で決まり、合計差1でも順位差になる", () => {
    // A: 合計28、I: 合計27。表示丸め値に依存せず A が1位
    const r = ok(build({ A: [5, 5, 5, 5, 5, 3], I: [5, 5, 5, 5, 4, 3] }, 1));
    expect(r.ranking[0].code).toBe("A");
    expect(r.ranking[1].code).toBe("I");
    expect(r.scores.A).toBeGreaterThan(r.scores.I);
    expect(r.tieInTopTwo).toBe(false);
  });

  it("T-SCORE-011 質問ID重複は定義エラー", () => {
    const dup = [...QUESTIONS.slice(0, 35), { ...QUESTIONS[0] }];
    expect(validateDefinition(dup)).toBe(false);
    expect(diagnose(dup, build(3))).toEqual({ ok: false, error: "INVALID_DEFINITION" });
  });

  it("T-SCORE-012 タイプ定義欠落は定義エラー", () => {
    const missing = QUESTIONS.filter((q) => q.typeCode !== "C");
    expect(diagnose(missing, build(3))).toMatchObject({ ok: false, error: "INVALID_DEFINITION" });
  });

  it("式: 合計6→0、18→50、30→100", () => {
    expect(scoreFromSum(6)).toBe(0);
    expect(scoreFromSum(18)).toBe(50);
    expect(scoreFromSum(30)).toBe(100);
  });

  it("全入力パターン相当: 2文字コードは常に異なる2タイプ", () => {
    let seed = 12345;
    const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff);
    for (let n = 0; n < 300; n++) {
      const a: Record<string, number> = {};
      for (const q of QUESTIONS) a[q.id] = 1 + Math.floor(rnd() * 5);
      const r = ok(a);
      expect(r.code).toHaveLength(2);
      expect(r.primaryType).not.toBe(r.secondaryType);
      const scores = r.ranking.map((x) => x.score);
      expect([...scores].sort((x, y) => y - x)).toEqual(scores);
    }
  });

  it("T-SCORE-013 固定fixtureの採点回帰（期待値は手計算）", () => {
    // R=[5,4,4,3,5,4]=25→79.1666…, I=[5,5,4,4,4,4]=26→83.33…, A=six(2)=12→25, S=six(3)=18→50, E=[1,1,1,1,1,2]=7→4.1666…, C=six(5)=30→100
    const r = ok(build({ R: [5, 4, 4, 3, 5, 4], I: [5, 5, 4, 4, 4, 4], A: six(2), S: six(3), E: [1, 1, 1, 1, 1, 2], C: six(5) }));
    expect(r.ranking.map((x) => x.code)).toEqual(["C", "I", "R", "S", "A", "E"]);
    expect(r.code).toBe("CI");
    expect(r.tieInTopTwo).toBe(false);
    expect(r.scores.C).toBe(100);
    expect(r.scores.I).toBeCloseTo(83.3333, 3);
    expect(r.scores.R).toBeCloseTo(79.1667, 3);
    expect(r.scores.S).toBe(50);
    expect(r.scores.A).toBe(25);
    expect(r.scores.E).toBeCloseTo(4.1667, 3);
  });
});
