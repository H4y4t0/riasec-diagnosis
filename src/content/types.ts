// 6タイプの静的定義。文言は docs/17_result_content.md §2 と docs/07 §2 に基づく。
export type TypeCode = "R" | "I" | "A" | "S" | "E" | "C";

export interface TypeDefinition {
  code: TypeCode;
  english: string;
  japanese: string;
  animal: string;
  direction: string;
  keywords: string;
}

export const TYPE_DEFINITIONS: readonly TypeDefinition[] = [
  { code: "R", english: "Realistic", japanese: "現実的", animal: "オオカミ", direction: "手や道具を使って形にする・実際に動かす", keywords: "実践・制作" },
  { code: "I", english: "Investigative", japanese: "研究的", animal: "フクロウ", direction: "調べる・観察する・仕組みを考える", keywords: "探究・分析" },
  { code: "A", english: "Artistic", japanese: "芸術的", animal: "ネコ", direction: "自分なりの発想を表現する・形にする", keywords: "表現・創造" },
  { code: "S", english: "Social", japanese: "社会的", animal: "イヌ", direction: "人を支える・教える・協力する", keywords: "支援・協力" },
  { code: "E", english: "Enterprising", japanese: "企業的", animal: "ライオン", direction: "目標を立て周囲を巻き込んで進める", keywords: "主導・企画" },
  { code: "C", english: "Conventional", japanese: "慣習的", animal: "リス", direction: "整理する・手順どおり正確に進める", keywords: "整理・正確" },
] as const;
