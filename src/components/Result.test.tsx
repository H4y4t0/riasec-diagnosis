import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { COMBO_CONTENT, RESULT_CONTENT, TYPE_CONTENT } from "../content/results";
import { QUESTIONS } from "../content/questions";
import { diagnose } from "../lib/diagnosis/scoring";
import { Result } from "./Result";
import { TYPE_DEFINITIONS } from "../content/types";

function html(answers: Record<string, number>) {
  const o = diagnose(QUESTIONS, answers);
  if (!o.ok) throw new Error("diagnose failed");
  return renderToStaticMarkup(<Result result={o.result} onRestart={() => {}} />);
}
function answersFor(values: Record<string, number>) {
  return Object.fromEntries(QUESTIONS.map((q) => [q.id, values[q.typeCode] ?? 3]));
}

describe("Result", () => {
  it("2文字コード・6タイプのスコア・共通補足を表示する", () => {
    const h = html(answersFor({ R: 5, I: 4 }));
    expect(h).toContain("RI");
    expect(h).toContain("探究型の実践家");
    expect((h.match(/ \/ 100/g) ?? []).length).toBe(6);
    expect(h).toContain("苦手・不向きという意味ではありません");
    expect(h).not.toContain("同点のタイプがあり");
  });
  it("T-035 ヒーローは1位のキャラクターだけを表示し、2位は動物ではなくモチーフで表す", () => {
    const h = html(answersFor({ R: 5, I: 4 }));
    expect((h.match(/<img/g) ?? []).length).toBe(1);
    expect(h).toContain("オオカミのキャラクター");
    expect(h).not.toContain("フクロウ");
    expect((h.match(/data-motif=/g) ?? []).length).toBe(4);
    expect(h).toContain("虫眼鏡・グラフ・電球は、2位の探究家（I）を表すモチーフです。");
    expect(h).toContain("1位 実践家（R）");
    expect(h).toContain("2位 探究家（I）");
    expect(h).not.toMatch(/（オオカミ）|（フクロウ）/);
    expect(h).toContain("<details");
  });
  it("同点時は同点の注記を表示する", () => {
    const h = html(answersFor({}));
    expect(h).toContain("同点のタイプがあり");
    expect(h).toContain("RI");
  });
  it("T-RESULT-003 30コードすべてで結果文と2文字コードを描画する", () => {
    const types = ["R", "I", "A", "S", "E", "C"] as const;
    let n = 0;
    for (const a of types) {
      for (const b of types) {
        if (a === b) continue;
        const h = html(answersFor({ [a]: 5, [b]: 4 }));
        const c = RESULT_CONTENT[a + b];
        expect(h, a + b).toContain(`aria-label="診断コード ${a}${b}"`);
        expect(h, a + b).toContain(c.title);
        expect((h.match(/<img/g) ?? []).length, a + b).toBe(1);
        for (const t of TYPE_DEFINITIONS) if (t.code !== a) expect(h, a + b).not.toContain(`${t.animal}のキャラクター`);
        expect(h, a + b).toContain(`2位の${TYPE_DEFINITIONS.find((t) => t.code === b)!.displayName}（${b}）を表すモチーフ`);
        const k = COMBO_CONTENT[a + b];
        expect(h, a + b).toContain(k.tagline);
        expect(h, a + b).toContain(k.body);
        for (const x of [...k.examples, ...k.environments, ...k.careerHints]) expect(h, a + b).toContain(x);
        expect(h, a + b).toContain(k.secondStrength);
        const t = TYPE_CONTENT[a];
        for (const x of [...t.features, ...t.values]) expect(h, a + b).toContain(x);
        expect(h, a + b).toContain(t.strength);
        expect(h, a + b).toContain(t.stress);
        for (const q of c.questions.split(/(?<=。)/)) expect(h, a + b).toContain(q.trim());
        expect(h, a + b).not.toContain("同点のタイプがあり");
        n++;
      }
    }
    expect(n).toBe(30);
  });
});
