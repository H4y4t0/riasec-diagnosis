import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { ANSWER_OPTIONS, QUESTIONS, QUESTION_BANK_VERSION } from "./questions";
import { TYPE_DEFINITIONS } from "./types";

const TYPE_CODES = TYPE_DEFINITIONS.map((t) => t.code);
const PAGE_SIZE = 6;

function readDoc14(): string {
  return readFileSync("docs/14_question_bank.md", "utf-8").split("\r\n").join("\n");
}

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
  it("uses Q-{type}-NN ids whose letter matches a known type code", () => {
    for (const q of QUESTIONS) {
      expect(q.id).toMatch(/^Q-[RIASEC]-0[1-6]$/);
      expect(q.id.charAt(2)).toBe(q.typeCode);
      expect(TYPE_CODES).toContain(q.typeCode);
    }
  });
  it("puts exactly one question of each type on every 6-question page (docs/18 §5.1)", () => {
    for (let p = 0; p < QUESTIONS.length / PAGE_SIZE; p++) {
      const page = QUESTIONS.slice(p * PAGE_SIZE, (p + 1) * PAGE_SIZE);
      expect([...page.map((q) => q.typeCode)].sort()).toEqual([...TYPE_CODES].sort());
      page.forEach((q) => expect(q.id.slice(-2)).toBe(String(p + 1).padStart(2, "0")));
    }
  });
  it("matches the docs/14 table (version, order, id, type and text)", () => {
    const doc = readDoc14();
    expect(doc).toContain(`質問バンク版: ${QUESTION_BANK_VERSION}`);
    const rows = [...doc.matchAll(/^\| (\d+) \| (Q-[RIASEC]-\d{2}) \| ([RIASEC]) \| \d \| (.+?) \| .+? \|$/gm)];
    expect(rows).toHaveLength(36);
    rows.forEach((m, i) => {
      const q = QUESTIONS[i];
      expect(Number(m[1])).toBe(q.order);
      expect(m[2]).toBe(q.id);
      expect(m[3]).toBe(q.typeCode);
      expect(m[4]).toBe(q.text);
    });
  });
  it("matches the docs/14 answer scale", () => {
    const doc = readDoc14();
    for (const o of ANSWER_OPTIONS) expect(doc).toContain(`| ${o.value} | ${o.label} |`);
    expect(ANSWER_OPTIONS.map((o) => o.value)).toEqual([5, 4, 3, 2, 1]);
  });
  it("does not ask about ability or skill (docs/14 §7)", () => {
    for (const q of QUESTIONS) expect(q.text).not.toMatch(/得意|できる|能力/);
  });
});
