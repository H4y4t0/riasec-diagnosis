// 結果カード(1080×1350)のレイアウト決定。純粋関数。回答明細・個人情報・内部IDは含めない（docs/13 §4）。
import { TYPE_DEFINITIONS, type TypeCode } from "../../content/types";
import type { DiagnosisResult } from "../diagnosis/scoring";

export const CARD_WIDTH = 1080;
export const CARD_HEIGHT = 1350;
export const SERVICE_NAME = "RIASEC診断";
export const CARD_NOTE = "自己理解の参考です。能力や適職を示すものではありません。";

// 6タイプのテーマ色（docs/08 §3: ブルー/パープル/コーラル/グリーン/オレンジ/ティール）。文字用は暗めの同系色。
export const TYPE_COLORS: Record<TypeCode, { accent: string; text: string }> = {
  R: { accent: "#6f8bb8", text: "#2c4a78" },
  I: { accent: "#9a74b8", text: "#5b3a7a" },
  A: { accent: "#e98a86", text: "#9a3b36" },
  S: { accent: "#7fa874", text: "#3c6a33" },
  E: { accent: "#e8a24a", text: "#8a4d0a" },
  C: { accent: "#5fb0b0", text: "#1f6666" },
};

export function characterImagePath(code: TypeCode): string {
  return `/images/characters/${code.toLowerCase()}/riasec-${code.toLowerCase()}-primary.png`;
}

export function cardFileName(result: DiagnosisResult): string {
  return `riasec-result-${result.code}.png`;
}

export interface CardModel {
  code: string;
  primary: { code: TypeCode; japanese: string; animal: string };
  secondary: { code: TypeCode; japanese: string };
  tieInTopTwo: boolean;
  rows: { code: TypeCode; japanese: string; rank: number; tied: boolean; score: number }[];
}

export function buildCardModel(result: DiagnosisResult): CardModel {
  const d = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;
  return {
    code: result.code,
    primary: { code: result.primaryType, japanese: d(result.primaryType).japanese, animal: d(result.primaryType).animal },
    secondary: { code: result.secondaryType, japanese: d(result.secondaryType).japanese },
    tieInTopTwo: result.tieInTopTwo,
    rows: result.ranking.map((r) => ({ code: r.code, japanese: d(r.code).japanese, rank: r.rank, tied: r.tied, score: r.score })),
  };
}
