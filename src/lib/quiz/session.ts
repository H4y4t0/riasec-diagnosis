// 診断途中の回答・現在位置のsessionStorage一時保存（docs/04 §6）。
// 保存対象は質問バンク版・質問ID・回答値・現在位置・更新時刻のみ。サーバー送信や他の永続ストレージは使わない。
// v2（QBank-0.2、2026-12-09）: 質問バンク版が異なる保存データは、同じIDでも別の質問なので復元しない。
import { QUESTION_BANK_VERSION, type Question } from "../../content/questions";

export const SESSION_KEY = "riasec-diagnosis-session-v2";
/** 以前の形式のキー。読み込み・削除時に消す（別の質問への誤復元を防ぐ）。 */
export const LEGACY_SESSION_KEYS = ["riasec-diagnosis-session-v1"] as const;
export const SCHEMA_VERSION = 2;

export type AnswerValue = 1 | 2 | 3 | 4 | 5;
export type AnswerMap = Record<string, AnswerValue>;

export interface QuizSession {
  schemaVersion: number;
  questionBankVersion: string;
  answers: AnswerMap;
  currentQuestionIndex: number;
  updatedAt: string;
}

export type StorageLike = Pick<Storage, "getItem" | "setItem" | "removeItem">;

export function isAnswerValue(v: unknown): v is AnswerValue {
  return typeof v === "number" && Number.isInteger(v) && v >= 1 && v <= 5;
}

/** 保存データを検証する。不整合ならnull（呼び出し側で破棄・新規開始）。 */
export function parseSession(
  raw: string | null,
  questions: readonly Question[],
  questionBankVersion: string = QUESTION_BANK_VERSION,
): QuizSession | null {
  if (raw === null) return null;
  let data: unknown;
  try {
    data = JSON.parse(raw);
  } catch {
    return null;
  }
  if (typeof data !== "object" || data === null) return null;
  const d = data as Record<string, unknown>;
  if (d.schemaVersion !== SCHEMA_VERSION) return null;
  if (d.questionBankVersion !== questionBankVersion) return null;
  if (typeof d.updatedAt !== "string") return null;
  if (typeof d.answers !== "object" || d.answers === null || Array.isArray(d.answers)) return null;
  const ids = new Set(questions.map((q) => q.id));
  const answers: AnswerMap = {};
  for (const [id, v] of Object.entries(d.answers as Record<string, unknown>)) {
    if (!ids.has(id) || !isAnswerValue(v)) return null;
    answers[id] = v;
  }
  const idx = d.currentQuestionIndex;
  if (typeof idx !== "number" || !Number.isInteger(idx) || idx < 0 || idx >= questions.length) return null;
  return { schemaVersion: SCHEMA_VERSION, questionBankVersion, answers, currentQuestionIndex: idx, updatedAt: d.updatedAt };
}

/** 復元。不正データは削除して null。ストレージ不可でも例外を投げない。 */
export function loadSession(storage: StorageLike | null, questions: readonly Question[]): QuizSession | null {
  if (!storage) return null;
  try {
    for (const key of LEGACY_SESSION_KEYS) storage.removeItem(key);
    const session = parseSession(storage.getItem(SESSION_KEY), questions);
    if (!session) storage.removeItem(SESSION_KEY);
    return session;
  } catch {
    return null;
  }
}

/** 保存。失敗時は false（メモリー上で継続し、復元不可の可能性を表示する）。 */
export function saveSession(
  storage: StorageLike | null,
  answers: AnswerMap,
  currentQuestionIndex: number,
  now: Date = new Date(),
): boolean {
  if (!storage) return false;
  const session: QuizSession = {
    schemaVersion: SCHEMA_VERSION,
    questionBankVersion: QUESTION_BANK_VERSION,
    answers,
    currentQuestionIndex,
    updatedAt: now.toISOString(),
  };
  try {
    storage.setItem(SESSION_KEY, JSON.stringify(session));
    return true;
  } catch {
    return false;
  }
}

export function clearSession(storage: StorageLike | null): void {
  try {
    storage?.removeItem(SESSION_KEY);
    for (const key of LEGACY_SESSION_KEYS) storage?.removeItem(key);
  } catch {
    // 削除失敗は無視（再読み込み時に検証され、不整合なら破棄される）
  }
}

/** 全質問に有効な回答があるか。 */
export function isComplete(answers: AnswerMap, questions: readonly Question[]): boolean {
  return questions.every((q) => isAnswerValue(answers[q.id]));
}

/** 最初の未回答位置。全回答済みなら -1。 */
export function firstUnansweredIndex(answers: AnswerMap, questions: readonly Question[]): number {
  return questions.findIndex((q) => !isAnswerValue(answers[q.id]));
}

export function getSessionStorage(): StorageLike | null {
  try {
    return typeof window !== "undefined" ? window.sessionStorage : null;
  } catch {
    return null;
  }
}
