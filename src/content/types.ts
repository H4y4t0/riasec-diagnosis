// 6タイプの静的定義。文言は docs/17_result_content.md §2 と docs/07 §2 に基づく。
export type TypeCode = "R" | "I" | "A" | "S" | "E" | "C";

export interface TypeDefinition {
  code: TypeCode;
  english: string;
  japanese: string;
  animal: string;
  direction: string;
  keywords: string;
  /** docs/18 §3.2 のタイプ色。base=塗り・バー、ink=文字/白文字背景（4.5:1以上）、tint=淡い背景 */
  color: { base: string; ink: string; tint: string };
}

export const TYPE_DEFINITIONS: readonly TypeDefinition[] = [
  { code: "R", english: "Realistic", japanese: "現実的", animal: "オオカミ", direction: "手や道具を使って形にする・実際に動かす", keywords: "実践・制作", color: { base: "#4E6496", ink: "#45598A", tint: "#E8ECF5" } },
  { code: "I", english: "Investigative", japanese: "研究的", animal: "フクロウ", direction: "調べる・観察する・仕組みを考える", keywords: "探究・分析", color: { base: "#7B5A9E", ink: "#6E4F90", tint: "#EFE8F6" } },
  { code: "A", english: "Artistic", japanese: "芸術的", animal: "ネコ", direction: "自分なりの発想を表現する・形にする", keywords: "表現・創造", color: { base: "#D9665E", ink: "#B84A44", tint: "#FBE9E6" } },
  { code: "S", english: "Social", japanese: "社会的", animal: "イヌ", direction: "人を支える・教える・協力する", keywords: "支援・協力", color: { base: "#6E8F55", ink: "#55713F", tint: "#EAF1E3" } },
  { code: "E", english: "Enterprising", japanese: "企業的", animal: "ライオン", direction: "目標を立て周囲を巻き込んで進める", keywords: "主導・企画", color: { base: "#E08A2E", ink: "#A35C12", tint: "#FCEEDD" } },
  { code: "C", english: "Conventional", japanese: "慣習的", animal: "リス", direction: "整理する・手順どおり正確に進める", keywords: "整理・正確", color: { base: "#3F8F8C", ink: "#2F7472", tint: "#E2F1F0" } },
] as const;
