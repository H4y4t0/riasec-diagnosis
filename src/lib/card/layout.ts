// 結果カード(1080×1350)のレイアウト決定。純粋関数。回答明細・個人情報・内部IDは含めない（docs/13 §4）。
import { COMBO_CONTENT } from "../../content/results";
import { TYPE_DEFINITIONS, comboName, type TypeCode } from "../../content/types";
import { heroArt } from "./heroArt";
import type { DiagnosisResult } from "../diagnosis/scoring";

export const CARD_WIDTH = 1080;
export const CARD_HEIGHT = 1350;
export const SERVICE_NAME = "RIASEC診断";
export const CARD_NOTE = "興味の傾向を示す診断です";
export const CARD_BOTTOM_MARGIN = 48; // docs/18 §7: 下端の余白は最低48px
export const SHARE_TEXT = "RIASEC診断で、自分の興味の傾向をのぞいてみました。";

// 共有URLはトップページのみ。結果コード・スコアをURLへ含めない（docs/18 §7）。
export function shareUrl(origin: string, basePath = ""): string {
  return `${origin}${basePath}/`;
}

export interface CardLayout {
  bandHeight: number;
  /** ヒーロー（800×800空間の構図をこの正方形へ縮小して描く。heroArt.ts） */
  hero: { x: number; y: number; size: number };
  codeY: number;
  nameY: number;
  taglineY: number;
  chipsY: number; // チップ上端
  chipHeight: number;
  legendY: number;
  tieY: number | null;
  scoresTop: number | null;
  scoreRowHeight: number;
  noteY: number; // 注記のベースライン
  contentBottom: number; // 描画内容の最下端
}

// 縦の配置を決める純粋関数。スコアなしでも、ありでも、下端に最低CARD_BOTTOM_MARGINを残す。
// キャラクター素材は800×800の正方形（足元の基準線=600/800）。構図の下端（640/800）より下に文字を置く。
export function computeCardLayout(opts: { showScores: boolean; tie: boolean }): CardLayout {
  const size = opts.showScores ? 460 : 720;
  const heroY = 116;
  const heroBottom = heroY + Math.round(size * 0.8); // 構図の下端（背景円の下端640/800、影の下端630/800）まで
  const codeY = heroBottom + 100; // 120pxの文字のベースライン
  const nameY = codeY + 74;
  const taglineY = nameY + 52;
  const chipsY = taglineY + 34;
  const chipHeight = 56;
  const legendY = chipsY + chipHeight + 40;
  let y = legendY;
  let tieY: number | null = null;
  if (opts.tie) {
    y += 44;
    tieY = y;
  }
  let scoresTop: number | null = null;
  const scoreRowHeight = 38;
  if (opts.showScores) {
    scoresTop = y + 28;
    y = scoresTop + 6 * scoreRowHeight;
  }
  const noteY = CARD_HEIGHT - CARD_BOTTOM_MARGIN - 6; // 文字の下端（ディセンダー）まで余白内に収める
  return {
    bandHeight: 24,
    hero: { x: Math.round((CARD_WIDTH - size) / 2), y: heroY, size },
    codeY,
    nameY,
    taglineY,
    chipsY,
    chipHeight,
    legendY,
    tieY,
    scoresTop,
    scoreRowHeight,
    noteY,
    contentBottom: y,
  };
}

// 6タイプのテーマ色。正本は types.ts（docs/18 §3.2）。文字用はink。
export const TYPE_COLORS: Record<TypeCode, { accent: string; text: string }> = Object.fromEntries(
  TYPE_DEFINITIONS.map((t) => [t.code, { accent: t.color.base, text: t.color.ink }]),
) as Record<TypeCode, { accent: string; text: string }>;

export function characterImagePath(code: TypeCode): string {
  return `/images/characters/${code.toLowerCase()}/riasec-${code.toLowerCase()}-primary.png`;
}

export function cardFileName(result: DiagnosisResult): string {
  return `riasec-result-${result.code}.png`;
}

export interface CardModel {
  code: string;
  primary: { code: TypeCode; displayName: string };
  secondary: { code: TypeCode; displayName: string };
  tieInTopTwo: boolean;
  /** 組み合わせ名（例: 探究型の実践家。docs/17 §2.1） */
  title: string;
  tagline: string;
  /** 2位モチーフの説明（カード上の凡例） */
  motifLegend: string;
  showScores: boolean;
  rows: { code: TypeCode; displayName: string; rank: number; tied: boolean; score: number }[];
}

// スコアは既定で載せない（docs/18 §7）。利用者が切り替えた場合だけ showScores=true。
export function buildCardModel(result: DiagnosisResult, showScores = false): CardModel {
  const d = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;
  return {
    code: result.code,
    primary: { code: result.primaryType, displayName: d(result.primaryType).displayName },
    secondary: { code: result.secondaryType, displayName: d(result.secondaryType).displayName },
    tieInTopTwo: result.tieInTopTwo,
    title: comboName(result.code),
    tagline: COMBO_CONTENT[result.code]?.tagline ?? "",
    motifLegend: heroArt(result.primaryType, result.secondaryType).secondaryLabel,
    showScores,
    rows: result.ranking.map((r) => ({ code: r.code, displayName: d(r.code).displayName, rank: r.rank, tied: r.tied, score: r.score })),
  };
}
