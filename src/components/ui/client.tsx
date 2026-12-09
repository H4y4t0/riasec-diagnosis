"use client";
// フックを使う部品。サーバーコンポーネントから読まれる index.tsx と分離する。
import { useEffect, useRef, type KeyboardEvent, type ReactNode } from "react";
import { ANSWER_OPTIONS } from "../../content/questions";
import type { AnswerValue } from "../../lib/quiz/session";
import styles from "./ui.module.css";

const SCALE_SIZE: Record<AnswerValue, string> = { 5: "lg", 4: "md", 3: "sm", 2: "md", 1: "lg" };

/** 5段階の回答ボタン（docs/18 §5.3）。ネイティブradioなので矢印キーで移動し、数字キー1〜5でも選択できる。 */
export function ScaleInput({ name, value, onChange, invalid, describedBy }: { name: string; value: AnswerValue | undefined; onChange: (v: AnswerValue) => void; invalid?: boolean; describedBy?: string }) {
  function onKeyDown(e: KeyboardEvent<HTMLDivElement>) {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    if (/^[1-5]$/.test(e.key)) {
      const v = Number(e.key) as AnswerValue;
      onChange(v);
      const el = e.currentTarget.querySelector<HTMLInputElement>(`input[value="${v}"]`);
      el?.focus();
      e.preventDefault();
    }
  }
  return (
    <div className={styles.scaleWrap}>
      <div role="radiogroup" aria-label="あてはまる度合い" aria-invalid={invalid || undefined} aria-describedby={describedBy} className={styles.scale} onKeyDown={onKeyDown}>
        {ANSWER_OPTIONS.map((o) => (
          <label key={o.value} className={[styles.scaleItem, styles[`size_${SCALE_SIZE[o.value as AnswerValue]}`]].join(" ")}>
            <input type="radio" name={name} value={o.value} checked={value === o.value} onChange={() => onChange(o.value as AnswerValue)} aria-label={`${o.label}（${o.value}）`} />
            <span className={styles.circle} aria-hidden="true">{value === o.value ? "✓" : ""}</span>
          </label>
        ))}
      </div>
      <div className={styles.scaleEnds} aria-hidden="true"><span>あてはまる</span><span>あてはまらない</span></div>
    </div>
  );
}

/** 確認ダイアログ。ネイティブ<dialog>のモーダルでフォーカスを閉じ込め、Escで閉じる。 */
export function Dialog({ open, title, onClose, children }: { open: boolean; title: string; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const d = ref.current;
    if (!d) return;
    if (open && !d.open) d.showModal();
    if (!open && d.open) d.close();
  }, [open]);
  return (
    <dialog ref={ref} className={styles.dialog} aria-labelledby="dialog-title" onClose={onClose}>
      <h2 id="dialog-title" className={styles.dialogTitle}>{title}</h2>
      {children}
    </dialog>
  );
}
