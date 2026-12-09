"use client";

import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { QUESTIONS, QUIZ_INSTRUCTION } from "../content/questions";
import { TYPE_DEFINITIONS } from "../content/types";
import {
  clearSession, getSessionStorage, isComplete, loadSession, saveSession,
  type AnswerMap, type AnswerValue,
} from "../lib/quiz/session";
import {
  answeredCount as countAnswered, isPageComplete, pageCount, pageOfIndex, pageQuestions, pageStartIndex, unansweredInPage,
} from "../lib/quiz/pages";
import { diagnose, type DiagnosisResult } from "../lib/diagnosis/scoring";
import { Result } from "./Result";
import { CharacterImage } from "./CharacterImage";
import { Button, ProgressBar } from "./ui";
import { Dialog, ScaleInput } from "./ui/client";
import styles from "./Quiz.module.css";
import { trackEvent } from "../lib/analytics/events";

type Phase = "intro" | "quiz" | "done";

const noopSubscribe = () => () => {};
const PAGES = pageCount(QUESTIONS);
const prefersReducedMotion = () => typeof window !== "undefined" && window.matchMedia?.("(prefers-reduced-motion: reduce)").matches === true;

// 静的出力とのhydration差異を避けるため、ブラウザー確定後にだけ本体を描画する（復元はその初期化時）。
export function Quiz() {
  const isClient = useSyncExternalStore(noopSubscribe, () => true, () => false);
  if (!isClient) return <p role="status">読み込み中…</p>;
  return <QuizBody />;
}

/** ページ完了ごとに色が付くシルエット。付くキャラクターはページ番号で固定し、回答内容とは無関係（結果を示唆しない）。 */
function Silhouettes({ completedPages }: { completedPages: number }) {
  return (
    <ul className={styles.silhouettes} aria-label="進み具合のキャラクター">
      {TYPE_DEFINITIONS.map((t, i) => (
        <li key={t.code} className={i < completedPages ? styles.colored : styles.gray}>
          <CharacterImage code={t.code} />
        </li>
      ))}
    </ul>
  );
}

function QuizBody() {
  const [restored] = useState(() => loadSession(getSessionStorage(), QUESTIONS));
  const [phase, setPhase] = useState<Phase>(restored ? "quiz" : "intro");
  const [answers, setAnswers] = useState<AnswerMap>(restored?.answers ?? {});
  const [page, setPage] = useState(pageOfIndex(restored?.currentQuestionIndex ?? 0));
  const [result, setResult] = useState<DiagnosisResult | null>(null);
  const [highlight, setHighlight] = useState<string[]>([]); // 「次へ」で未回答と判定された質問ID
  const [announce, setAnnounce] = useState("");
  const [saveFailed, setSaveFailed] = useState(false);
  const [confirmRestart, setConfirmRestart] = useState(false);
  const headingRef = useRef<HTMLHeadingElement>(null);
  const rootRef = useRef<HTMLElement>(null);
  const moved = useRef(false);
  const startTracked = useRef(restored !== null); // 復元時は開始済みとして扱う

  // ページ切替後はフォーカスを見出しへ移し、先頭へ戻す（初回表示を除く）。
  useEffect(() => {
    if (moved.current) {
      headingRef.current?.focus();
      window.scrollTo?.({ top: 0 });
    }
  }, [page, phase]);

  function persist(nextAnswers: AnswerMap, nextPage: number) {
    setSaveFailed(!saveSession(getSessionStorage(), nextAnswers, pageStartIndex(nextPage)));
  }

  function focusQuestion(id: string, smooth: boolean) {
    const el = rootRef.current?.querySelector<HTMLElement>(`[data-qid="${id}"]`);
    if (!el) return;
    el.scrollIntoView?.({ block: "center", behavior: smooth && !prefersReducedMotion() ? "smooth" : "auto" });
  }

  function select(questionId: string, value: AnswerValue) {
    const next = { ...answers, [questionId]: value };
    // 診断開始：新規セッション（復元なし）での最初の回答時に1回だけ。回答値は送らない。
    if (Object.keys(answers).length === 0 && !startTracked.current) {
      startTracked.current = true;
      trackEvent("diagnosis_start");
    }
    setAnswers(next);
    setHighlight((h) => h.filter((id) => id !== questionId));
    setAnnounce("");
    persist(next, page);
    // 次の未回答の質問へ穏やかにスクロールする（自動でページ移動はしない。reduced-motion時はしない）。
    const nextQ = unansweredInPage(QUESTIONS, page, next)[0];
    if (nextQ && !prefersReducedMotion()) focusQuestion(nextQ.id, true);
  }

  function go(nextPage: number) {
    moved.current = true;
    setHighlight([]);
    setAnnounce("");
    setPage(nextPage);
    persist(answers, nextPage);
  }

  function next() {
    const missing = unansweredInPage(QUESTIONS, page, answers);
    if (missing.length > 0) {
      setHighlight(missing.map((q) => q.id));
      setAnnounce(`未回答が${missing.length}問あります`);
      focusQuestion(missing[0].id, false);
      rootRef.current?.querySelector<HTMLInputElement>(`[data-qid="${missing[0].id}"] input`)?.focus();
      return;
    }
    if (page < PAGES - 1) {
      go(page + 1);
      return;
    }
    const firstMissing = QUESTIONS.findIndex((q) => answers[q.id] === undefined);
    if (firstMissing >= 0 || !isComplete(answers, QUESTIONS)) {
      go(pageOfIndex(Math.max(firstMissing, 0)));
      return;
    }
    // 診断完了：結果をメモリー上で計算し、成功時のみ回答ドラフトを削除する。結果は保存・送信しない。
    const outcome = diagnose(QUESTIONS, answers);
    if (!outcome.ok) {
      setAnnounce("結果を計算できませんでした。もう一度お試しください。");
      return;
    }
    clearSession(getSessionStorage());
    trackEvent("diagnosis_complete");
    moved.current = true;
    setSaveFailed(false);
    setResult(outcome.result);
    setPhase("done");
  }

  function restart() {
    clearSession(getSessionStorage());
    startTracked.current = false;
    moved.current = true;
    setAnswers({});
    setResult(null);
    setPage(0);
    setHighlight([]);
    setAnnounce("");
    setSaveFailed(false);
    setConfirmRestart(false);
    setPhase("intro");
  }

  if (phase === "done" && result) {
    return <Result result={result} headingRef={headingRef} onRestart={restart} />;
  }

  if (phase === "intro") {
    return (
      <section aria-labelledby="quiz-title" ref={rootRef}>
        <h1 id="quiz-title" ref={headingRef} tabIndex={-1}>RIASEC診断</h1>
        <p className={styles.lead}>36問・約5分・登録不要。結果は6つのタイプの興味の傾向で表示されます。</p>
        <Silhouettes completedPages={0} />
        <ul className={styles.howto}>
          <li>ふだんの自分に近いものを選んでください。正解・不正解はありません。</li>
          <li>経験がないことは、その場面にいたらどう感じそうかで答えてください。</li>
          <li>回答はこのブラウザー内だけで扱い、外部へ送りません。</li>
        </ul>
        <Button onClick={() => { moved.current = true; setPhase("quiz"); }}>診断をはじめる</Button>
      </section>
    );
  }

  const questions = pageQuestions(QUESTIONS, page);
  const isLast = page === PAGES - 1;
  const answeredCount = countAnswered(QUESTIONS, answers);
  const remaining = unansweredInPage(QUESTIONS, page, answers).length;
  const completedPages = Array.from({ length: PAGES }, (_, p) => p).filter((p) => isPageComplete(QUESTIONS, p, answers)).length;

  return (
    <section aria-labelledby="quiz-title" ref={rootRef}>
      <h1 id="quiz-title" ref={headingRef} tabIndex={-1} className={styles.pageTitle}>ページ {page + 1} / {PAGES}</h1>
      <p className={styles.instruction}>{QUIZ_INSTRUCTION}</p>
      <p className={styles.progressText}>
        <span>ページ {page + 1} / {PAGES}</span>
        <span>{answeredCount} / {QUESTIONS.length} 回答済み</span>
      </p>
      <ProgressBar answered={answeredCount} total={QUESTIONS.length} label="診断の進み具合" />
      <Silhouettes completedPages={completedPages} />
      {saveFailed && (
        <p role="status" className={styles.notice}>
          この環境では回答を一時保存できません。ページを再読み込みすると回答が失われる可能性があります。
        </p>
      )}
      <p role="status" aria-live="polite" className={styles.announce}>{announce}</p>
      <ol className={styles.questions}>
        {questions.map((q) => {
          const selected = answers[q.id];
          const invalid = highlight.includes(q.id);
          const msgId = `${q.id}-msg`;
          return (
            <li key={q.id} data-qid={q.id} className={[styles.question, selected !== undefined ? styles.answered : "", invalid ? styles.invalid : ""].join(" ")}>
              <p className={styles.qtext}><span className={styles.qno}>Q{q.order}.</span> {q.text}</p>
              <ScaleInput name={q.id} value={selected} onChange={(v) => select(q.id, v)} invalid={invalid} describedBy={invalid ? msgId : undefined} />
              {invalid && <p id={msgId} className={styles.error}>この質問が未回答です</p>}
            </li>
          );
        })}
      </ol>
      <div className={styles.bar}>
        <Button variant="secondary" onClick={() => go(page - 1)} disabled={page === 0}>戻る</Button>
        <Button onClick={next}>{isLast ? "結果を見る" : remaining > 0 ? `次へ（あと${remaining}問）` : "次へ"}</Button>
      </div>
      <p className={styles.restart}>
        <button type="button" className={styles.link} onClick={() => setConfirmRestart(true)}>最初からやり直す</button>
      </p>
      <Dialog open={confirmRestart} title="最初からやり直しますか？" onClose={() => setConfirmRestart(false)}>
        <p>これまでの回答はすべて消えます。</p>
        <div className={styles.dialogActions}>
          <Button variant="secondary" onClick={() => setConfirmRestart(false)}>続ける</Button>
          <Button onClick={restart}>やり直す</Button>
        </div>
      </Dialog>
    </section>
  );
}
