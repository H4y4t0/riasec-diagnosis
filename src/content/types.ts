// 6タイプの静的定義。文言は docs/17_result_content.md §2 と docs/07 §2 に基づく。
export type TypeCode = "R" | "I" | "A" | "S" | "E" | "C";

export interface TypeDefinition {
  code: TypeCode;
  english: string;
  /** 理論上のRIASEC分類名（Holland）の日本語訳。利用者向けの表示名ではない */
  japanese: string;
  /** 利用者向けの表示名（職業・活動への興味を表す名詞。docs/17 §2、T-035） */
  displayName: string;
  /** 2位として1位の表示名に添える形（例: 探究型）。組み合わせ名は「{2位の修飾}の{1位の表示名}」 */
  modifier: string;
  animal: string;
  direction: string;
  keywords: string;
  /** docs/18 §3.2 のタイプ色。base=塗り・バー、ink=文字/白文字背景（4.5:1以上）、tint=淡い背景 */
  color: { base: string; ink: string; tint: string };
}

export const TYPE_DEFINITIONS: readonly TypeDefinition[] = [
  { code: "R", english: "Realistic", japanese: "現実的", displayName: "実践家", modifier: "実践型", animal: "オオカミ", direction: "手や道具を使って形にする・実際に動かす", keywords: "実践・制作", color: { base: "#4E6496", ink: "#45598A", tint: "#E8ECF5" } },
  { code: "I", english: "Investigative", japanese: "研究的", displayName: "探究家", modifier: "探究型", animal: "フクロウ", direction: "調べる・観察する・仕組みを考える", keywords: "探究・分析", color: { base: "#7B5A9E", ink: "#6E4F90", tint: "#EFE8F6" } },
  { code: "A", english: "Artistic", japanese: "芸術的", displayName: "表現者", modifier: "表現型", animal: "ネコ", direction: "自分なりの発想を表現する・形にする", keywords: "表現・創造", color: { base: "#D9665E", ink: "#B84A44", tint: "#FBE9E6" } },
  { code: "S", english: "Social", japanese: "社会的", displayName: "支援者", modifier: "支援型", animal: "イヌ", direction: "人を支える・教える・協力する", keywords: "支援・協力", color: { base: "#6E8F55", ink: "#55713F", tint: "#EAF1E3" } },
  { code: "E", english: "Enterprising", japanese: "企業的", displayName: "推進者", modifier: "推進型", animal: "ライオン", direction: "目標を立て周囲を巻き込んで進める", keywords: "主導・企画", color: { base: "#E08A2E", ink: "#A35C12", tint: "#FCEEDD" } },
  { code: "C", english: "Conventional", japanese: "慣習的", displayName: "整理者", modifier: "整理型", animal: "リス", direction: "整理する・手順どおり正確に進める", keywords: "整理・正確", color: { base: "#3F8F8C", ink: "#2F7472", tint: "#E2F1F0" } },
] as const;

/** 30コードの組み合わせ名（例: RI → 探究型の実践家）。2位の要素を1位の名詞に添える（docs/17 §2）。 */
export function comboName(code: string): string {
  const d = (c: string) => TYPE_DEFINITIONS.find((t) => t.code === c);
  const first = d(code[0]);
  const second = d(code[1]);
  if (!first || !second || first === second || code.length !== 2) throw new Error(`invalid code: ${code}`);
  return `${second.modifier}の${first.displayName}`;
}
