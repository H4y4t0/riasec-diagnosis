// 結果ヒーローの構図（docs/18 §6.3、T-035）。結果画面（SVG）と共有カード（Canvas）で共通に使う純粋データ。
// 座標はキャラクター表示用PNGと同じ800×800の正方形空間。1位はキャラクターとタイプ色、2位は動物を出さず
// タイプごとのモチーフ（図形アイコン）とタイプ色で表す。アイコンは本プロジェクトで独自に描いた単純図形。
import { TYPE_DEFINITIONS, type TypeCode } from "../../content/types";

export const HERO_SIZE = 800;
/** アイコンの座標系（24×24、線幅2の線画） */
export const ICON_GRID = 24;

export interface Motif {
  /** モチーフの名前（読み上げ・凡例用） */
  label: string;
  /** 24×24グリッドのSVGパス（線で描く。塗りなし） */
  icons: readonly { name: string; paths: readonly string[] }[];
}

const r1 = (n: number) => Math.round(n * 100) / 100;

/** 歯の数・外径・内径から歯車の輪郭パスを作る（中心12,12）。 */
export function gearPath(teeth = 8, outer = 10, inner = 7.6): string {
  const pts: string[] = [];
  const step = (Math.PI * 2) / teeth;
  for (let i = 0; i < teeth; i++) {
    const a = i * step - Math.PI / 2;
    for (const [da, r] of [[-0.22, inner], [-0.12, outer], [0.12, outer], [0.22, inner]] as const) {
      const t = a + da * step * 2;
      pts.push(`${r1(12 + r * Math.cos(t))} ${r1(12 + r * Math.sin(t))}`);
    }
  }
  return `M${pts.join(" L")} Z`;
}

/** 5角の星（中心12,12）。 */
export function starPath(outer = 10, inner = 4.2): string {
  const pts: string[] = [];
  for (let i = 0; i < 10; i++) {
    const a = (i * Math.PI) / 5 - Math.PI / 2;
    const r = i % 2 === 0 ? outer : inner;
    pts.push(`${r1(12 + r * Math.cos(a))} ${r1(12 + r * Math.sin(a))}`);
  }
  return `M${pts.join(" L")} Z`;
}

const circle = (cx: number, cy: number, r: number) => `M${cx - r} ${cy} a${r} ${r} 0 1 0 ${r * 2} 0 a${r} ${r} 0 1 0 ${-r * 2} 0`;

export const MOTIFS: Readonly<Record<TypeCode, Motif>> = {
  R: {
    label: "歯車・ハンマー・ナット",
    icons: [
      { name: "歯車", paths: [gearPath(), circle(12, 12, 3)] },
      { name: "ハンマー", paths: ["M4 4 h10 v5 h-10 z", "M9 9 V21", "M14 6.5 h4"] },
      { name: "ナット", paths: ["M12 3 L19.8 7.5 V16.5 L12 21 L4.2 16.5 V7.5 Z", circle(12, 12, 3.5)] },
    ],
  },
  I: {
    label: "虫眼鏡・グラフ・電球",
    icons: [
      { name: "虫眼鏡", paths: [circle(10, 10, 6), "M14.5 14.5 L20.5 20.5"] },
      { name: "グラフ", paths: ["M3 20.5 H21", "M7 20.5 V13", "M12 20.5 V7", "M17 20.5 V10"] },
      { name: "電球", paths: ["M12 3 a6 6 0 0 0 -3.5 10.9 V16 h7 v-2.1 A6 6 0 0 0 12 3 z", "M9.5 19 h5", "M10.5 21.5 h3"] },
    ],
  },
  A: {
    label: "星・パレット・音符",
    icons: [
      { name: "星", paths: [starPath()] },
      { name: "パレット", paths: ["M12 3 a9 9 0 1 0 0 18 c1.6 0 2.2 -1.2 1.6 -2.4 c-0.7 -1.3 0.2 -2.6 1.6 -2.6 H17 a4 4 0 0 0 4 -4 C21 6.8 17 3 12 3 z", circle(7.5, 11, 1.3), circle(10.5, 7, 1.3), circle(15, 7.5, 1.3)] },
      { name: "音符", paths: ["M9 18 V5.5 L19 3.5 V16", circle(6.5, 18, 2.5), circle(16.5, 16, 2.5)] },
    ],
  },
  S: {
    label: "ハート・吹き出し・手をつなぐ人",
    icons: [
      { name: "ハート", paths: ["M12 20 C5.5 15.5 3 12 3 8.8 A4.6 4.6 0 0 1 12 6.8 A4.6 4.6 0 0 1 21 8.8 C21 12 18.5 15.5 12 20 Z"] },
      { name: "吹き出し", paths: ["M4 5 H20 V15 H11 L7 19 V15 H4 Z", "M8 10 h8"] },
      { name: "人", paths: [circle(7.5, 7, 2.6), circle(16.5, 7, 2.6), "M2.5 20 a5 5 0 0 1 10 0", "M11.5 20 a5 5 0 0 1 10 0"] },
    ],
  },
  E: {
    label: "旗・上向きの矢印・メガホン",
    icons: [
      { name: "旗", paths: ["M5 21.5 V3", "M5 4 H18 L15 8 L18 12 H5"] },
      { name: "上向きの矢印", paths: ["M3 18 L9 12 L13 16 L21 8", "M15 8 H21 V14"] },
      { name: "メガホン", paths: ["M3 10 V14 H7 L16 19 V5 L7 10 Z", "M19.5 9 a4 4 0 0 1 0 6"] },
    ],
  },
  C: {
    label: "チェックリスト・格子・カレンダー",
    icons: [
      { name: "チェックリスト", paths: ["M5 3 H19 V21 H5 Z", "M8 8.5 L9.5 10 L12 7.5", "M8 14.5 L9.5 16 L12 13.5", "M14 9 H16.5", "M14 15 H16.5"] },
      { name: "格子", paths: ["M4 4 H20 V20 H4 Z", "M9.33 4 V20", "M14.67 4 V20", "M4 9.33 H20", "M4 14.67 H20"] },
      { name: "カレンダー", paths: ["M4 6 H20 V20 H4 Z", "M4 10 H20", "M8 3 V7", "M16 3 V7"] },
    ],
  },
};

/**
 * 2位モチーフの配置枠（800空間の中心座標と一辺）。6体の切り出しはすべて
 * x 165〜635・y 186〜600（下端=足元の基準線）に収まるため、その外側の余白だけを使う（layout.testで検査）。
 */
export const MOTIF_SLOTS: readonly { cx: number; cy: number; size: number; rotate: number }[] = [
  { cx: 92, cy: 96, size: 104, rotate: -8 },
  { cx: 712, cy: 100, size: 100, rotate: 6 },
  { cx: 80, cy: 400, size: 96, rotate: 4 },
  { cx: 720, cy: 430, size: 104, rotate: -6 },
];

export interface HeroArt {
  /** 背景の円（描画順）。1位の円が主役、2位の円は補助 */
  circles: { cx: number; cy: number; r: number; fill: string }[];
  /** 足元の影 */
  ground: { cx: number; cy: number; rx: number; ry: number; fill: string };
  /** 2位モチーフの配置（アイコンは2位のタイプ色の線画） */
  motifs: { cx: number; cy: number; size: number; rotate: number; paths: readonly string[]; name: string }[];
  primaryColor: string;
  secondaryColor: string;
  /** 2位を表すモチーフの説明（読み上げ・凡例用） */
  secondaryLabel: string;
}

const def = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;

export function heroArt(primary: TypeCode, secondary: TypeCode): HeroArt {
  const p = def(primary);
  const s = def(secondary);
  const motif = MOTIFS[secondary];
  return {
    circles: [
      { cx: 660, cy: 150, r: 150, fill: s.color.tint },
      { cx: 400, cy: 380, r: 260, fill: p.color.tint },
    ],
    ground: { cx: 400, cy: 604, rx: 220, ry: 26, fill: p.color.base + "33" },
    motifs: MOTIF_SLOTS.map((slot, i) => {
      const icon = motif.icons[i % motif.icons.length];
      return { ...slot, paths: icon.paths, name: icon.name };
    }),
    primaryColor: p.color.base,
    secondaryColor: s.color.base,
    secondaryLabel: `${motif.label}は、2位の${s.displayName}（${s.code}）を表すモチーフです。`,
  };
}
