import Link from "next/link";
import type { ButtonHTMLAttributes, CSSProperties, ReactNode } from "react";
import { TYPE_DEFINITIONS, type TypeCode } from "../../content/types";
import { CharacterImage } from "../CharacterImage";
import styles from "./ui.module.css";

/** タイプ色のCSS変数。値は types.ts が正本（docs/18 §3.2）。 */
export function typeStyle(code: TypeCode): CSSProperties {
  const c = TYPE_DEFINITIONS.find((t) => t.code === code)!.color;
  return { "--type-base": c.base, "--type-ink": c.ink, "--type-tint": c.tint } as CSSProperties;
}

export function Card({ as: Tag = "div", code, className, children }: { as?: "div" | "li" | "section"; code?: TypeCode; className?: string; children: ReactNode }) {
  return <Tag className={[styles.card, className].filter(Boolean).join(" ")} style={code ? typeStyle(code) : undefined}>{children}</Tag>;
}

type Variant = "primary" | "secondary" | "ghost";
export function Button({ variant = "primary", className, ...rest }: { variant?: Variant } & ButtonHTMLAttributes<HTMLButtonElement>) {
  return <button type="button" className={[styles.button, styles[variant], className].filter(Boolean).join(" ")} {...rest} />;
}
/** ボタン見た目のリンク（ページ遷移用） */
export function ButtonLink({ href, variant = "primary", children }: { href: string; variant?: Variant; children: ReactNode }) {
  return <Link href={href} className={[styles.button, styles[variant]].join(" ")}>{children}</Link>;
}

/** キャラクター画像＋白縁のステッカー */
export function Sticker({ code, className }: { code: TypeCode; className?: string }) {
  return <span className={[styles.sticker, className].filter(Boolean).join(" ")}><CharacterImage code={code} /></span>;
}

/** タイプ色の丸とコード。色だけに頼らず文字を併記する。 */
export function TypeBadge({ code, label }: { code: TypeCode; label?: string }) {
  return <span className={styles.badge} style={typeStyle(code)}><span className={styles.dot} aria-hidden="true">{code}</span>{label ? <span>{label}</span> : null}</span>;
}

/** 6セグメントの進捗。回答数に比例して埋まる（位置ではない）。 */
export function ProgressBar({ answered, total, segments = 6, label }: { answered: number; total: number; segments?: number; label: string }) {
  const per = total / segments;
  return (
    <div className={styles.progress} role="progressbar" aria-label={label} aria-valuemin={0} aria-valuemax={total} aria-valuenow={answered}>
      {Array.from({ length: segments }, (_, i) => {
        const fill = Math.min(1, Math.max(0, (answered - i * per) / per));
        return <span key={i} className={styles.segment}><span className={styles.segmentFill} style={{ width: `${fill * 100}%` }} /></span>;
      })}
    </div>
  );
}

/** タイプ色のスコアバー。数値と順位を文字でも示し、色だけに頼らない。 */
export function ScoreBar({ code, label, score, tied }: { code: TypeCode; label: string; score: number; tied?: boolean }) {
  return (
    <div className={styles.scoreBar} style={typeStyle(code)}>
      <span className={styles.scoreLabel}><span className={styles.dot} aria-hidden="true">{code}</span>{label}{tied ? "（同点）" : ""}</span>
      <span className={styles.scoreValue}>{Math.round(score)} / 100</span>
      <span className={styles.scoreTrack} aria-hidden="true"><span className={styles.scoreFill} style={{ width: `${score}%` }} /></span>
    </div>
  );
}
