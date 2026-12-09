import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../../content/questions";
import {
  LEGACY_SESSION_KEYS, SESSION_KEY, clearSession, firstUnansweredIndex, isComplete, loadSession, saveSession, type StorageLike,
} from "./session";
import { QUESTION_BANK_VERSION } from "../../content/questions";

const V = QUESTION_BANK_VERSION;

function memStorage(): StorageLike & { map: Map<string, string> } {
  const map = new Map<string, string>();
  return {
    map,
    getItem: (k) => map.get(k) ?? null,
    setItem: (k, v) => void map.set(k, v),
    removeItem: (k) => void map.delete(k),
  };
}

describe("quiz session", () => {
  it("round-trips answers and position", () => {
    const s = memStorage();
    expect(saveSession(s, { "Q-I-01": 4, "Q-S-01": 2 }, 2)).toBe(true);
    const loaded = loadSession(s, QUESTIONS);
    expect(loaded?.answers).toEqual({ "Q-I-01": 4, "Q-S-01": 2 });
    expect(loaded?.currentQuestionIndex).toBe(2);
  });
  it("stores only bank version, ids, values, position and timestamp", () => {
    const s = memStorage();
    saveSession(s, { "Q-I-01": 4 }, 1);
    const obj = JSON.parse(s.map.get(SESSION_KEY)!);
    expect(Object.keys(obj).sort()).toEqual(["answers", "currentQuestionIndex", "questionBankVersion", "schemaVersion", "updatedAt"]);
    expect(obj.questionBankVersion).toBe(V);
  });
  it("does not restore answers saved for another question bank version", () => {
    const s = memStorage();
    s.setItem(SESSION_KEY, JSON.stringify({ schemaVersion: 2, questionBankVersion: "QBank-0.1", answers: { "Q-I-01": 4 }, currentQuestionIndex: 1, updatedAt: "x" }));
    expect(loadSession(s, QUESTIONS)).toBeNull();
    expect(s.map.has(SESSION_KEY)).toBe(false);
  });
  it("removes legacy v1 data on load and on clear", () => {
    const s = memStorage();
    const legacy = LEGACY_SESSION_KEYS[0];
    s.setItem(legacy, JSON.stringify({ schemaVersion: 1, answers: { "Q-I-01": 4 }, currentQuestionIndex: 1, updatedAt: "x" }));
    expect(loadSession(s, QUESTIONS)).toBeNull();
    expect(s.map.has(legacy)).toBe(false);
    s.setItem(legacy, "{}");
    clearSession(s);
    expect(s.map.size).toBe(0);
  });
  it.each([
    ["invalid json", "{"],
    ["unknown schema", JSON.stringify({ schemaVersion: 1, questionBankVersion: V, answers: {}, currentQuestionIndex: 0, updatedAt: "x" })],
    ["missing bank version", JSON.stringify({ schemaVersion: 2, answers: {}, currentQuestionIndex: 0, updatedAt: "x" })],
    ["unknown id", JSON.stringify({ schemaVersion: 2, questionBankVersion: V, answers: { "Q-X-99": 3 }, currentQuestionIndex: 0, updatedAt: "x" })],
    ["out of range value", JSON.stringify({ schemaVersion: 2, questionBankVersion: V, answers: { "Q-I-01": 6 }, currentQuestionIndex: 0, updatedAt: "x" })],
    ["non-integer value", JSON.stringify({ schemaVersion: 2, questionBankVersion: V, answers: { "Q-I-01": 2.5 }, currentQuestionIndex: 0, updatedAt: "x" })],
    ["bad index", JSON.stringify({ schemaVersion: 2, questionBankVersion: V, answers: {}, currentQuestionIndex: 36, updatedAt: "x" })],
    ["array answers", JSON.stringify({ schemaVersion: 2, questionBankVersion: V, answers: [], currentQuestionIndex: 0, updatedAt: "x" })],
  ])("discards %s and removes the stored data", (_n, raw) => {
    const s = memStorage();
    s.setItem(SESSION_KEY, raw);
    expect(loadSession(s, QUESTIONS)).toBeNull();
    expect(s.map.has(SESSION_KEY)).toBe(false);
  });
  it("clear removes data", () => {
    const s = memStorage();
    saveSession(s, {}, 0);
    clearSession(s);
    expect(s.map.size).toBe(0);
  });
  it("does not throw when storage is unavailable or failing", () => {
    expect(saveSession(null, {}, 0)).toBe(false);
    expect(loadSession(null, QUESTIONS)).toBeNull();
    const bad: StorageLike = {
      getItem: () => { throw new Error("x"); },
      setItem: () => { throw new Error("x"); },
      removeItem: () => { throw new Error("x"); },
    };
    expect(saveSession(bad, {}, 0)).toBe(false);
    expect(loadSession(bad, QUESTIONS)).toBeNull();
    expect(() => clearSession(bad)).not.toThrow();
  });
  it("detects completion and first unanswered", () => {
    const all = Object.fromEntries(QUESTIONS.map((q) => [q.id, 3 as const]));
    expect(isComplete(all, QUESTIONS)).toBe(true);
    expect(firstUnansweredIndex(all, QUESTIONS)).toBe(-1);
    const partial = { ...all };
    delete (partial as Record<string, unknown>)["Q-R-01"];
    expect(isComplete(partial, QUESTIONS)).toBe(false);
    expect(firstUnansweredIndex(partial, QUESTIONS)).toBe(2);
  });
});
