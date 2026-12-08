import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../content/questions";
import { diagnose } from "../lib/diagnosis/scoring";
import { Result } from "./Result";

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
    expect(h).toContain("仕組みをたしかめながら作る");
    expect((h.match(/ \/ 100/g) ?? []).length).toBe(6);
    expect(h).toContain("苦手・不向きという意味ではありません");
    expect(h).not.toContain("同点のタイプがあり");
  });
  it("同点時は同点の注記を表示する", () => {
    const h = html(answersFor({}));
    expect(h).toContain("同点のタイプがあり");
    expect(h).toContain("RI");
  });
});
