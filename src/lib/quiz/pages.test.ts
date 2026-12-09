import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../../content/questions";
import { answeredCount, isPageComplete, pageCount, pageOfIndex, pageQuestions, pageStartIndex, unansweredInPage } from "./pages";

describe("quiz pages (docs/18 §5.1)", () => {
  it("6ページで、各ページにR/I/A/S/E/Cが1問ずつ入る", () => {
    expect(pageCount(QUESTIONS)).toBe(6);
    for (let p = 0; p < 6; p++) {
      const types = pageQuestions(QUESTIONS, p).map((q) => q.typeCode).sort();
      expect(types).toEqual(["A", "C", "E", "I", "R", "S"]);
    }
  });
  it("ページ番号と先頭位置の変換", () => {
    expect(pageOfIndex(0)).toBe(0);
    expect(pageOfIndex(5)).toBe(0);
    expect(pageOfIndex(6)).toBe(1);
    expect(pageOfIndex(35)).toBe(5);
    expect(pageStartIndex(3)).toBe(18);
  });
  it("未回答・完了判定", () => {
    const ids = pageQuestions(QUESTIONS, 0).map((q) => q.id);
    const answers = { [ids[0]]: 3 as const, [ids[1]]: 5 as const };
    expect(unansweredInPage(QUESTIONS, 0, answers).map((q) => q.id)).toEqual(ids.slice(2));
    expect(isPageComplete(QUESTIONS, 0, answers)).toBe(false);
    const all = Object.fromEntries(ids.map((id) => [id, 1 as const]));
    expect(isPageComplete(QUESTIONS, 0, all)).toBe(true);
    expect(answeredCount(QUESTIONS, answers)).toBe(2);
  });
});
