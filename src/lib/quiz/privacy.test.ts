import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

// 回答の外部送信・永続保存を行うAPIを診断UI/保存モジュールが使っていないことの静的検査。
// 実ブラウザーでのネットワーク監視テストはT-011（Playwright）で実施する。
const FILES = ["src/components/Quiz.tsx", "src/lib/quiz/session.ts", "src/lib/quiz/pages.ts"];
const FORBIDDEN = ["fetch(", "XMLHttpRequest", "sendBeacon", "WebSocket", "localStorage", "indexedDB", "document.cookie", "console."];

describe("quiz privacy (static)", () => {
  for (const f of FILES) {
    it(`${f} uses no network/persistent storage/logging API`, () => {
      const src = readFileSync(f, "utf8");
      for (const word of FORBIDDEN) expect(src, word).not.toContain(word);
    });
  }
});
