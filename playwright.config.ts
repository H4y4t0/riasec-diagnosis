import { defineConfig } from "@playwright/test";
import path from "node:path";

// 静的出力(out/)を配信して検証する。ブラウザーは端末のMicrosoft Edgeを使う（ダウンロード不要）。
// CIなど環境にEdgeがない場合は PW_CHANNEL=chrome 等で変更、または PW_CHANNEL= で同梱Chromiumを使う。
const channel = process.env.PW_CHANNEL ?? "msedge";

export default defineConfig({
  testDir: path.join(__dirname, "e2e"),
  timeout: 30_000,
  fullyParallel: true,
  reporter: [["list"]],
  use: { baseURL: "http://127.0.0.1:4173", channel: channel || undefined },
  webServer: {
    command: "node e2e/serve-out.mjs",
    url: "http://127.0.0.1:4173/",
    reuseExistingServer: true,
  },
});
