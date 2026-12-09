// 結果カード(1080×1350)のレイアウト決定。純粋関数。回答明細・個人情報・内部IDは含めない（docs/13 §4）。
import { COMBO_CONTENT, RESULT_CONTENT } from "../../content/results";
import { TYPE_DEFINITIONS, type TypeCode } from "../../content/types";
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
  primaryImage: { x: number; y: number; w: number; h: number };
  secondaryCircle: { cx: number; cy: number; r: number };
  codeY: number;
  titleY: number;
  taglineY: number;
  namesY: number;
  tieY: number | null;
  scoresTop: number | null;
  scoreRowHeight: number;
  noteY: number; // 注記のベースライン
  contentBottom: number; // 描画内容の最下端
}

// 縦の配置を決める純粋関数。スコアなしでも、ありでも、下端に最低CARD_BOTTOM_MARGINを残す。
export function computeCardLayout(opts: { showScores: boolean; tie: boolean; imageAspect: number }): CardLayout {
  // 画像の縦横比によらず、高さが上限を超えないよう幅を縮める（下端余白の確保）
  const maxBox = opts.showScores ? 420 : 560;
  const imgW = Math.round(Math.min(maxBox, maxBox / opts.imageAspect));
  const imgH = Math.round(imgW * opts.imageAspect);
  const imgY = 150;
  let y = imgY + imgH + 24;
  const codeY = y + 96;
  const titleY = codeY + 64;
  const taglineY = titleY + 50;
  const namesY = taglineY + 54;
  y = namesY;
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
    primaryImage: { x: Math.round((CARD_WIDTH - imgW) / 2), y: imgY, w: imgW, h: imgH },
    secondaryCircle: { cx: CARD_WIDTH - 170, cy: 250, r: 90 },
    codeY,
    titleY,
    taglineY,
    namesY,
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
  primary: { code: TypeCode; japanese: string; animal: string };
  secondary: { code: TypeCode; japanese: string };
  tieInTopTwo: boolean;
  title: string;
  tagline: string;
  showScores: boolean;
  rows: { code: TypeCode; japanese: string; rank: number; tied: boolean; score: number }[];
}

// スコアは既定で載せない（docs/18 §7）。利用者が切り替えた場合だけ showScores=true。
export function buildCardModel(result: DiagnosisResult, showScores = false): CardModel {
  const d = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;
  return {
    code: result.code,
    primary: { code: result.primaryType, japanese: d(result.primaryType).japanese, animal: d(result.primaryType).animal },
    secondary: { code: result.secondaryType, japanese: d(result.secondaryType).japanese },
    tieInTopTwo: result.tieInTopTwo,
    title: RESULT_CONTENT[result.code]?.title ?? "",
    tagline: COMBO_CONTENT[result.code]?.tagline ?? "",
    showScores,
    rows: result.ranking.map((r) => ({ code: r.code, japanese: d(r.code).japanese, rank: r.rank, tied: r.tied, score: r.score })),
  };
}
