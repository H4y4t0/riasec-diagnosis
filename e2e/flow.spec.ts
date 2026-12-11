import { test, expect } from "@playwright/test";
import { answerPage, startQuiz } from "./helpers";

const KEY = "riasec-diagnosis-session-v2";

test("E2E-001/004/007/010 診断完走→結果→再診断、完了時にドラフト削除", async ({ page }) => {
  await startQuiz(page);
  for (let p = 0; p < 6; p++) {
    await expect(page.getByRole("heading", { level: 1 })).toContainText(`ページ ${p + 1} / 6`);
    // T-035: 回答中の画面にはキャラクターを表示しない（進捗はテキストとバー）
    await expect(page.locator('section[aria-labelledby="quiz-title"] img')).toHaveCount(0);
    await expect(page.getByText(`${p * 6} / 36 回答済み`)).toBeVisible();
    await answerPage(page, 4);
    const last = p === 5;
    await page.getByRole("button", { name: last ? "結果を見る" : "次へ" }).click();
  }
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  expect(await page.evaluate((k) => sessionStorage.getItem(k), KEY)).toBeNull();
  await expect(page.getByRole("button", { name: /もう一度|やり直/ }).first()).toBeVisible();
});

test("E2E-003 未回答がある場合は次へ進めない", async ({ page }) => {
  await startQuiz(page);
  await page.getByRole("button", { name: /^次へ/ }).click();
  await expect(page.getByRole("heading", { level: 1 })).toContainText("ページ 1 / 6");
  await expect(page.getByText("この質問が未回答です").first()).toBeVisible();
});

test("E2E-009 再読み込みで回答と位置が復元される", async ({ page }) => {
  await startQuiz(page);
  await answerPage(page, 3);
  await page.getByRole("button", { name: "次へ" }).click();
  await expect(page.getByRole("heading", { level: 1 })).toContainText("ページ 2 / 6");
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toContainText("ページ 2 / 6");
  await expect(page.getByText(/6 \/ 36 回答済み/)).toBeVisible();
});

test("キーボードだけで開始・回答・次へが操作できる", async ({ page }) => {
  await page.goto("/diagnosis/");
  const start = page.getByRole("button", { name: "診断をはじめる" });
  await start.focus();
  await page.keyboard.press("Enter");
  const first = page.locator("[data-qid]").first().locator("input[type=radio]").first();
  await first.focus();
  await page.keyboard.press("Space");
  await expect(first).toBeChecked();
  await page.keyboard.press("ArrowRight");
  await expect(page.locator("[data-qid]").first().locator("input:checked")).toHaveCount(1);
});

test("再診断ダイアログ: Escで閉じる・フォーカスがダイアログ内に留まる", async ({ page }) => {
  await startQuiz(page);
  await page.getByRole("button", { name: "最初からやり直す" }).click();
  const dialog = page.getByRole("dialog");
  await expect(dialog).toBeVisible();
  for (let i = 0; i < 6; i++) {
    await page.keyboard.press("Tab");
    // モーダル中はフォーカスがダイアログ内、またはブラウザーUI(body)にあり、背景ページの要素には移らない
    expect(await page.evaluate(() => { const a = document.activeElement; return a === document.body || !!a?.closest("dialog"); })).toBe(true);
  }
  await page.keyboard.press("Escape");
  await expect(dialog).toBeHidden();
});

test("T-035 結果ヒーロー: 1位だけキャラクター、2位はモチーフと名詞の組み合わせ名", async ({ page }) => {
  await startQuiz(page);
  for (let p = 0; p < 6; p++) {
    await answerPage(page, 3); // 全タイプ同点 → 固定順でRI
    await page.getByRole("button", { name: p === 5 ? "結果を見る" : "次へ" }).click();
  }
  const hero = page.locator("section[aria-labelledby=result-title] > div").first();
  await expect(hero.getByText("探究型の実践家")).toBeVisible();
  await expect(hero.locator("img")).toHaveCount(1);
  await expect(hero.locator("img")).toHaveAttribute("alt", /オオカミ/);
  await expect(hero.locator("[data-motif]")).toHaveCount(4);
  await expect(hero.getByText("2位の探究家（I）を表すモチーフ")).toBeVisible();
  await expect(page.locator("body")).not.toContainText("（オオカミ）");
});
