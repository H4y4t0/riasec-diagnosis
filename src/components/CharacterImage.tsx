import { characterImagePath } from "../lib/card/layout";
import { TYPE_DEFINITIONS, type TypeCode } from "../content/types";

// 6体の個別素材を表示する。画像は装飾扱いではなくタイプ名のテキストと併記する（docs/08 §6）。
export function CharacterImage({ code, className }: { code: TypeCode; className?: string }) {
  const d = TYPE_DEFINITIONS.find((t) => t.code === code)!;
  // eslint-disable-next-line @next/next/no-img-element -- 静的エクスポート。画像最適化サーバーを使わない
  return <img src={characterImagePath(code)} alt={`${d.displayName}を表す${d.animal}のキャラクター`} className={className} width={800} height={800} style={{ maxWidth: "100%", height: "auto" }} />;
}
