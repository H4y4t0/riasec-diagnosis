import { describe, expect, it } from "vitest";
import { QUESTIONS } from "./questions";
import { TYPE_DEFINITIONS } from "./types";

describe("question bank", () => {
  it("has 36 unique questions with sequential order", () => {
    expect(QUESTIONS).toHaveLength(36);
    expect(new Set(QUESTIONS.map((q) => q.id)).size).toBe(36);
    QUESTIONS.forEach((q, i) => expect(q.order).toBe(i + 1));
  });
  it("has 6 questions per type and no adjacent same type", () => {
    for (const t of TYPE_DEFINITIONS) {
      expect(QUESTIONS.filter((q) => q.typeCode === t.code)).toHaveLength(6);
    }
    for (let i = 1; i < QUESTIONS.length; i++) {
      expect(QUESTIONS[i].typeCode).not.toBe(QUESTIONS[i - 1].typeCode);
    }
  });
});
