import { expect, type Page } from "@playwright/test";

/** 現在のページの全質問へ同じ値で回答する（ラジオをクリック） */
export async function answerPage(page: Page, value: number) {
  const items = page.locator("[data-qid]");
  const n = await items.count();
  for (let i = 0; i < n; i++) {
    const radio = items.nth(i).locator(`input[type=radio][value="${value}"]`);
    // 固定の操作バーに隠れないよう中央へスクロールし、入力要素自体をクリックする
    await radio.evaluate((el) => { el.scrollIntoView({ block: "center" }); (el as HTMLInputElement).click(); });
    await expect(radio).toBeChecked();
  }
}

export async function startQuiz(page: Page) {
  await page.goto("/diagnosis/");
  await page.getByRole("button", { name: "診断をはじめる" }).click();
}
