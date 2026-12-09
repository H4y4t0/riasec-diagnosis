import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { TYPE_DEFINITIONS } from "../../content/types";
import { TYPE_COLORS } from "../../lib/card/layout";
import { Button, Card, Sticker, TypeBadge, typeStyle } from "./index";

function lum(hex: string) {
  const v = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2];
}
const ratio = (a: string, b: string) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };

describe("type colors (docs/18 §3.2)", () => {
  it("ink は白・紙色の上で4.5:1以上", () => {
    for (const t of TYPE_DEFINITIONS) {
      expect(ratio(t.color.ink, "#FFFFFF")).toBeGreaterThanOrEqual(4.5);
      expect(ratio(t.color.ink, "#FBF8F3")).toBeGreaterThanOrEqual(4.5);
    }
  });
  it("カード描画も types.ts の値を使う", () => {
    for (const t of TYPE_DEFINITIONS) expect(TYPE_COLORS[t.code]).toEqual({ accent: t.color.base, text: t.color.ink });
  });
  it("基本トークン（本文・補助文字）のコントラスト", () => {
    expect(ratio("#24212B", "#FBF8F3")).toBeGreaterThanOrEqual(14);
    expect(ratio("#5E5A66", "#FBF8F3")).toBeGreaterThanOrEqual(4.5);
  });
});
describe("ui components", () => {
  it("TypeBadge は文字を併記しCSS変数を設定する", () => {
    const h = renderToStaticMarkup(<TypeBadge code="R" label="現実的" />);
    expect(h).toContain("現実的");
    expect(h).toContain("--type-ink:#45598A");
    expect(typeStyle("A")).toMatchObject({ "--type-base": "#D9665E" });
  });
  it("Button/Card/Sticker が描画できる", () => {
    expect(renderToStaticMarkup(<Button variant="secondary">戻る</Button>)).toContain('type="button"');
    expect(renderToStaticMarkup(<Card code="S">x</Card>)).toContain("--type-tint:#EAF1E3");
    expect(renderToStaticMarkup(<Sticker code="C" />)).toContain("リス");
  });
});

import { ProgressBar } from "./index";
import { ScaleInput } from "./client";
describe("ProgressBar / ScaleInput (docs/18 §5.3-5.4)", () => {
  it("ProgressBar は回答数に比例して埋まる", () => {
    const h = renderToStaticMarkup(<ProgressBar answered={9} total={36} label="進み" />);
    expect(h).toContain('aria-valuenow="9"');
    expect(h).toContain("width:100%"); // 1セグメント目（6問）
    expect(h).toContain("width:50%"); // 2セグメント目（3/6）
    expect(h).toContain("width:0%");
  });
  it("ScaleInput は radiogroup・5択・完全なラベルを持ち、選択は✓で示す", () => {
    const h = renderToStaticMarkup(<ScaleInput name="q" value={4} onChange={() => {}} />);
    expect(h).toContain('role="radiogroup"');
    expect((h.match(/type="radio"/g) ?? []).length).toBe(5);
    expect(h).toContain("とてもあてはまる（5）");
    expect(h).toContain("まったくあてはまらない（1）");
    expect(h).toContain("✓");
    expect(h.indexOf("（5）")).toBeLessThan(h.indexOf("（1）")); // 左から5→1
  });
});
