import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { SiteShell, THEORY_NOTICE } from "./SiteShell";

describe("SiteShell footer (LC-002)", () => {
  const html = renderToStaticMarkup(<SiteShell><p>body</p></SiteShell>);

  it("shows the user-specified theory/unofficial notice verbatim in the footer", () => {
    expect(THEORY_NOTICE).toBe("本診断は、John L. Hollandが提唱したRIASEC（ホランド理論）の6つの興味領域を参考に、独自に作成した質問と結果説明を用いています。Holland本人や既存の検査機関等が監修・承認した公式診断ではありません。");
    const footer = html.slice(html.indexOf("<footer"));
    expect(footer).toContain(THEORY_NOTICE);
  });

  it("does not name the operator or M&U", () => {
    const footer = html.slice(html.indexOf("<footer"));
    expect(footer).not.toMatch(/M&amp;U|M&U|運営者/);
  });
});
