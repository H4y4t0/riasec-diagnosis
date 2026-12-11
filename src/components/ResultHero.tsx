import type { CSSProperties } from "react";
import { TYPE_DEFINITIONS, comboName, type TypeCode } from "../content/types";
import { HERO_SIZE, ICON_GRID, MOTIFS, heroArt } from "../lib/card/heroArt";
import { CharacterImage } from "./CharacterImage";
import styles from "./ResultHero.module.css";

const def = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;

/** 24×24グリッドの線画アイコン（2位モチーフ・凡例で共通） */
export function MotifIcon({ code, index = 0, className }: { code: TypeCode; index?: number; className?: string }) {
  const icon = MOTIFS[code].icons[index];
  return (
    <svg viewBox={`0 0 ${ICON_GRID} ${ICON_GRID}`} className={className} aria-hidden="true" focusable="false">
      {icon.paths.map((d) => <path key={d} d={d} fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" />)}
    </svg>
  );
}

/**
 * 結果ヒーロー（docs/18 §6.3、T-035）。1位はキャラクターとタイプ色でメインに、
 * 2位は動物を出さず、タイプのモチーフとタイプ色で表す。構図は共有カードと共通（lib/card/heroArt.ts）。
 */
export function ResultHero({ code, primary, secondary, tagline, headingRef }: {
  code: string;
  primary: TypeCode;
  secondary: TypeCode;
  tagline?: string;
  headingRef?: React.Ref<HTMLHeadingElement>;
}) {
  const p = def(primary);
  const s = def(secondary);
  const art = heroArt(primary, secondary);
  const vars = {
    "--main-base": p.color.base, "--main-ink": p.color.ink, "--main-tint": p.color.tint,
    "--sub-base": s.color.base, "--sub-ink": s.color.ink, "--sub-tint": s.color.tint,
  } as CSSProperties;
  return (
    <div className={styles.hero} style={vars}>
      <div className={styles.art}>
        <svg viewBox={`0 0 ${HERO_SIZE} ${HERO_SIZE}`} className={styles.artBg} aria-hidden="true" focusable="false">
          {art.circles.map((c) => <circle key={`${c.cx}-${c.cy}`} cx={c.cx} cy={c.cy} r={c.r} fill={c.fill} />)}
          <ellipse cx={art.ground.cx} cy={art.ground.cy} rx={art.ground.rx} ry={art.ground.ry} fill={art.ground.fill} />
          {art.motifs.map((m) => (
            <g key={`${m.cx}-${m.cy}`} data-motif={m.name} transform={`translate(${m.cx} ${m.cy}) rotate(${m.rotate}) scale(${m.size / ICON_GRID}) translate(${-ICON_GRID / 2} ${-ICON_GRID / 2})`}>
              {m.paths.map((d) => <path key={d} d={d} fill="none" stroke={art.secondaryColor} strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" />)}
            </g>
          ))}
        </svg>
        <CharacterImage code={primary} className={styles.artImg} />
      </div>
      <div className={styles.text}>
        <h1 id="result-title" ref={headingRef} tabIndex={-1} className={styles.eyebrow}>あなたの興味傾向</h1>
        <p className={styles.code} aria-label={`診断コード ${code}`}>
          <span className={styles.codeMain}>{code[0]}</span><span className={styles.codeSub}>{code[1]}</span>
        </p>
        <p className={styles.name}>{comboName(code)}</p>
        {tagline && <p className={styles.tagline}>{tagline}</p>}
        <ul className={styles.chips} aria-label="上位2タイプ">
          <li className={styles.chipMain}><MotifIcon code={primary} className={styles.chipIcon} />1位 {p.displayName}（{p.code}）</li>
          <li className={styles.chipSub}><MotifIcon code={secondary} className={styles.chipIcon} />2位 {s.displayName}（{s.code}）</li>
        </ul>
        <p className={styles.legend}>{art.secondaryLabel}</p>
      </div>
    </div>
  );
}
