import { test, expect } from "@playwright/test";
import fs from "node:fs";
import { createRequire } from "node:module";
import { answerPage, startQuiz } from "./helpers";

const require = createRequire(__filename);
const axeSource = fs.readFileSync(require.resolve("axe-core/axe.min.js"), "utf8");
const PAGES = ["/", "/diagnosis/", "/types/", "/privacy/", "/terms/"];

for (const path of PAGES) {
  test(`a11y(axe) ${path}`, async ({ page }) => {
    await page.goto(path);
    await page.evaluate(axeSource);
    const violations = await page.evaluate(async () => {
      // @ts-expect-error axeはページ内に注入される
      const r = await window.axe.run(document, { runOnly: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "best-practice"] });
      return r.violations.map((v: { id: string; impact: string; nodes: { target: string[] }[] }) => `${v.id}(${v.impact}): ${v.nodes.map((n) => n.target.join(" ")).slice(0, 3).join(", ")}`);
    });
    expect(violations).toEqual([]);
  });

  test(`出典・非公式表示がフッターにある(LC-002) ${path}`, async ({ page }) => {
    await page.goto(path);
    const notice = page.locator("footer [data-testid=theory-notice]");
    await expect(notice).toBeVisible();
    await expect(notice).toContainText("John L. Hollandが提唱したRIASEC（ホランド理論）");
    await expect(notice).toContainText("監修・承認した公式診断ではありません。");
  });

  test(`横スクロールなし(360px) ${path}`, async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    await page.goto(path);
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(0);
  });
}

test("a11y(axe) 診断ページ・結果画面", async ({ page }) => {
  await startQuiz(page);
  const run = async () => {
    await page.evaluate(axeSource);
    return page.evaluate(async () => {
      // @ts-expect-error axeはページ内に注入される
      const r = await window.axe.run(document, { runOnly: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "best-practice"] });
      return r.violations.map((v: { id: string; impact: string; nodes: { target: string[] }[] }) => `${v.id}(${v.impact}): ${v.nodes.map((n) => n.target.join(" ")).slice(0, 3).join(", ")}`);
    });
  };
  expect(await run()).toEqual([]);
  for (let p = 0; p < 6; p++) {
    await answerPage(page, p % 5 + 1);
    await page.getByRole("button", { name: p === 5 ? "結果を見る" : "次へ" }).click();
  }
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  expect(await run()).toEqual([]);
});

test("外部通信なし: 診断完走中、同一オリジン以外へリクエストしない・Cookieなし", async ({ page, context }) => {
  const external: string[] = [];
  const posts: string[] = [];
  page.on("request", (r) => {
    const u = new URL(r.url());
    if (u.protocol.startsWith("http") && u.origin !== "http://127.0.0.1:4173") external.push(r.url());
    // Next.jsのリンク先読み(HEAD)は本文を持たないため除外し、送信系メソッドと本文付き要求を検出する
    if (!["GET", "HEAD"].includes(r.method()) || r.postData()) posts.push(`${r.method()} ${r.url()}`);
  });
  await startQuiz(page);
  for (let p = 0; p < 6; p++) {
    await answerPage(page, 5);
    await page.getByRole("button", { name: p === 5 ? "結果を見る" : "次へ" }).click();
  }
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  expect(external).toEqual([]);
  expect(posts).toEqual([]);
  expect(await context.cookies()).toEqual([]);
});

test("直接アクセス/結果状態なしでも安全に表示される(404)", async ({ page }) => {
  const res = await page.goto("/result/");
  expect(res?.status()).toBe(404);
});
