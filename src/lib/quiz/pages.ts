// 6問×6ページの分割（docs/18 §5.1）。各ページにR/I/A/S/E/Cが1問ずつ入る固定順（質問バンクの表示順）。
import type { Question } from "../../content/questions";
import { isAnswerValue, type AnswerMap } from "./session";

export const PAGE_SIZE = 6;

export function pageCount(questions: readonly Question[]): number {
  return Math.ceil(questions.length / PAGE_SIZE);
}

/** currentQuestionIndex からページ番号（0始まり）を算出する。 */
export function pageOfIndex(index: number): number {
  return Math.max(0, Math.floor(index / PAGE_SIZE));
}

/** ページの先頭の質問位置（sessionStorageのcurrentQuestionIndexとして保存する値）。 */
export function pageStartIndex(page: number): number {
  return page * PAGE_SIZE;
}

export function pageQuestions(questions: readonly Question[], page: number): readonly Question[] {
  return questions.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE);
}

export function unansweredInPage(questions: readonly Question[], page: number, answers: AnswerMap): Question[] {
  return pageQuestions(questions, page).filter((q) => !isAnswerValue(answers[q.id]));
}

export function answeredCount(questions: readonly Question[], answers: AnswerMap): number {
  return questions.filter((q) => isAnswerValue(answers[q.id])).length;
}

/** ページ内の全質問が回答済みか。シルエットの色付けは回答内容と無関係にページ番号で固定する。 */
export function isPageComplete(questions: readonly Question[], page: number, answers: AnswerMap): boolean {
  return unansweredInPage(questions, page, answers).length === 0;
}
