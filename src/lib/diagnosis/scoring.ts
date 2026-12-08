// 採点・順位・上位2タイプ判定。正本: docs/07_diagnosis_logic_design.md §4–§5。
// 副作用のない純粋関数。回答・結果をログ出力・送信しない。
import type { Question } from "../../content/questions";
import type { TypeCode } from "../../content/types";

export const ALGORITHM_VERSION = "ALG-0.1";
/** 同点時の固定順（技術的なタイブレーク専用。理論的優劣を意味しない）。 */
export const TIE_BREAK_ORDER: readonly TypeCode[] = ["R", "I", "A", "S", "E", "C"];
export const QUESTIONS_PER_TYPE = 6;
const MIN_ANSWER = 1;
const MAX_ANSWER = 5;

export type ScoreSet = Record<TypeCode, number>;

export interface RankedType {
  code: TypeCode;
  /** 丸め前の0〜100スコア */
  score: number;
  /** 1〜6（タイブレーク後。同点でも重複しない） */
  rank: number;
  /** 他のタイプと丸め前スコアが同点か */
  tied: boolean;
}

export interface DiagnosisResult {
  scores: ScoreSet;
  ranking: RankedType[];
  primaryType: TypeCode;
  secondaryType: TypeCode;
  /** 上位2タイプの2文字コード（例: "RI"） */
  code: string;
  /** 上位2タイプのいずれかが他タイプと同点（「同点を含む順位」表示の対象） */
  tieInTopTwo: boolean;
  algorithmVersion: string;
}

export type ScoringErrorCode =
  | "INVALID_DEFINITION"
  | "MISSING_ANSWER"
  | "INVALID_VALUE"
  | "UNKNOWN_QUESTION_ID";

export type ScoringOutcome =
  | { ok: true; result: DiagnosisResult }
  | { ok: false; error: ScoringErrorCode; questionId?: string };

function fail(error: ScoringErrorCode, questionId?: string): ScoringOutcome {
  return questionId === undefined ? { ok: false, error } : { ok: false, error, questionId };
}

/** score = ((sum / 6) - 1) / 4 * 100 = (sum - 6) / 24 * 100 */
export function scoreFromSum(sum: number): number {
  return ((sum / QUESTIONS_PER_TYPE - 1) / (MAX_ANSWER - MIN_ANSWER)) * 100;
}

/** 質問定義の検証: ID重複、6タイプ×6問。 */
export function validateDefinition(questions: readonly Question[]): boolean {
  const ids = new Set(questions.map((q) => q.id));
  if (ids.size !== questions.length) return false;
  return TIE_BREAK_ORDER.every(
    (t) => questions.filter((q) => q.typeCode === t).length === QUESTIONS_PER_TYPE,
  );
}

/**
 * 順位付け。整数合計で比較し、浮動小数点誤差による順位変動を避ける
 * （全タイプ6問のため合計の大小＝スコアの大小）。
 */
function rank(sums: Record<TypeCode, number>): RankedType[] {
  const sorted = [...TIE_BREAK_ORDER].sort((a, b) => {
    const d = sums[b] - sums[a];
    return d !== 0 ? d : TIE_BREAK_ORDER.indexOf(a) - TIE_BREAK_ORDER.indexOf(b);
  });
  return sorted.map((code, i) => ({
    code,
    score: scoreFromSum(sums[code]),
    rank: i + 1,
    tied: TIE_BREAK_ORDER.some((o) => o !== code && sums[o] === sums[code]),
  }));
}

export function diagnose(
  questions: readonly Question[],
  answers: Readonly<Record<string, unknown>>,
): ScoringOutcome {
  if (!validateDefinition(questions)) return fail("INVALID_DEFINITION");
  const known = new Set(questions.map((q) => q.id));
  for (const key of Object.keys(answers)) {
    if (!known.has(key)) return fail("UNKNOWN_QUESTION_ID", key);
  }
  const sums: Record<TypeCode, number> = { R: 0, I: 0, A: 0, S: 0, E: 0, C: 0 };
  for (const q of questions) {
    const v = Object.prototype.hasOwnProperty.call(answers, q.id) ? answers[q.id] : undefined;
    if (v === undefined) return fail("MISSING_ANSWER", q.id);
    if (typeof v !== "number" || !Number.isInteger(v) || v < MIN_ANSWER || v > MAX_ANSWER) {
      return fail("INVALID_VALUE", q.id);
    }
    sums[q.typeCode] += v;
  }
  const ranking = rank(sums);
  const [first, second] = ranking;
  const scores = Object.fromEntries(ranking.map((r) => [r.code, r.score])) as ScoreSet;
  return {
    ok: true,
    result: {
      scores,
      ranking,
      primaryType: first.code,
      secondaryType: second.code,
      code: `${first.code}${second.code}`,
      tieInTopTwo: first.tied || second.tied,
      algorithmVersion: ALGORITHM_VERSION,
    },
  };
}
