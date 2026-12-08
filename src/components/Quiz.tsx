"use client";

import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { ANSWER_OPTIONS, QUESTIONS, QUIZ_INSTRUCTION } from "../content/questions";
import {
  clearSession, firstUnansweredIndex, getSessionStorage, isComplete, loadSession, saveSession,
  type AnswerMap, type AnswerValue,
} from "../lib/quiz/session";
import { diagnose, type DiagnosisResult } from "../lib/diagnosis/scoring";
import { Result } from "./Result";
import styles from "./Quiz.module.css";
import { trackEvent } from "../lib/analytics/events";

type Phase = "quiz" | "done";

const noopSubscribe = () => () => {};

// 静的出力とのhydration差異を避けるため、ブラウザー確定後にだけ本体を描画する（復元はその初期化時）。
export function Quiz() {
  const isClient = useSyncExternalStore(noopSubscribe, () => true, () => false);
  if (!isClient) return <p role="status">読み込み中…</p>;
  return <QuizBody />;
}

function QuizBody() {
  const [restored] = useState(() => loadSession(getSessionStorage(), QUESTIONS));
  const [phase, setPhase] = useState<Phase>("quiz");
  const [answers, setAnswers] = useState<AnswerMap>(restored?.answers ?? {});
  const [index, setIndex] = useState(restored?.currentQuestionIndex ?? 0);
  const [result, setResult] = useState<DiagnosisResult | null>(null);
  const [error, setError] = useState(false);
  const [saveFailed, setSaveFailed] = useState(false);
  const headingRef = useRef<HTMLHeadingElement>(null);
  const moved = useRef(false);
  const startTracked = useRef(restored !== null); // 復元時は開始済みとして扱う

  // 質問切替後はフォーカスを質問見出しへ移す（初回表示を除く）。
  useEffect(() => {
    if (moved.current) headingRef.current?.focus();
  }, [index, phase]);

  function persist(nextAnswers: AnswerMap, nextIndex: number) {
    setSaveFailed(!saveSession(getSessionStorage(), nextAnswers, nextIndex));
  }

  function select(questionId: string, value: AnswerValue) {
    const next = { ...answers, [questionId]: value };
    // 診断開始：新規セッション（復元なし）での最初の回答時に1回だけ。回答値は送らない。
    if (Object.keys(answers).length === 0 && !startTracked.current) {
      startTracked.current = true;
      trackEvent("diagnosis_start");
    }
    setAnswers(next);
    setError(false);
    persist(next, index);
  }

  function go(nextIndex: number) {
    moved.current = true;
    setError(false);
    setIndex(nextIndex);
    persist(answers, nextIndex);
  }

  function next() {
    const q = QUESTIONS[index];
    if (answers[q.id] === undefined) {
      setError(true);
      return;
    }
    if (index < QUESTIONS.length - 1) {
      go(index + 1);
      return;
    }
    const missing = firstUnansweredIndex(answers, QUESTIONS);
    if (missing >= 0 || !isComplete(answers, QUESTIONS)) {
      go(missing);
      return;
    }
    // 診断完了：結果をメモリー上で計算し、成功時のみ回答ドラフトを削除する。結果は保存・送信しない。
    const outcome = diagnose(QUESTIONS, answers);
    if (!outcome.ok) {
      setError(true);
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
    setIndex(0);
    setError(false);
    setSaveFailed(false);
    setPhase("quiz");
  }

  if (phase === "done" && result) {
    return <Result result={result} headingRef={headingRef} onRestart={restart} />;
  }

  const q = QUESTIONS[index];
  const selected = answers[q.id];
  const isLast = index === QUESTIONS.length - 1;
  const answeredCount = QUESTIONS.filter((x) => answers[x.id] !== undefined).length;
  const errorId = "quiz-error";

  return (
    <section aria-labelledby="quiz-title">
      <h1 id="quiz-title">RIASEC診断</h1>
      <p className={styles.instruction}>{QUIZ_INSTRUCTION}</p>
      <p className={styles.progressText}>
        <span>質問 {index + 1} / {QUESTIONS.length}</span>
        <span>回答済み {answeredCount} / {QUESTIONS.length}</span>
      </p>
      <progress className={styles.progress} max={QUESTIONS.length} value={index + 1} aria-label="診断の進み具合" />
      {saveFailed && (
        <p role="status" className={styles.notice}>
          この環境では回答を一時保存できません。ページを再読み込みすると回答が失われる可能性があります。
        </p>
      )}
      <fieldset className={styles.fieldset} aria-describedby={error ? errorId : undefined}>
        <legend>
          <h2 ref={headingRef} tabIndex={-1} className={styles.question}>
            <span className={styles.qno}>Q{index + 1}.</span> {q.text}
          </h2>
        </legend>
        <div className={styles.options}>
          {ANSWER_OPTIONS.map((o) => (
            <label key={o.value} className={`${styles.option} ${selected === o.value ? styles.selected : ""}`}>
              <input
                type="radio"
                name={q.id}
                value={o.value}
                checked={selected === o.value}
                onChange={() => select(q.id, o.value)}
              />
              <span>{o.label}</span>
            </label>
          ))}
        </div>
      </fieldset>
      {error && (
        <p id={errorId} role="alert" className={styles.error}>
          この質問に回答してから次へ進んでください。
        </p>
      )}
      <div className={styles.nav}>
        <button type="button" className={styles.secondary} onClick={() => go(index - 1)} disabled={index === 0}>
          戻る
        </button>
        <button type="button" className={styles.primary} onClick={next}>
          {isLast ? "回答を完了する" : "次へ"}
        </button>
      </div>
      <p className={styles.restart}>
        <button type="button" className={styles.link} onClick={restart}>最初からやり直す</button>
      </p>
    </section>
  );
}
