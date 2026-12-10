import { configDefaults, defineConfig } from "vitest/config";

// e2e/ はPlaywright（npm run test:e2e）で実行する。
export default defineConfig({
  test: { exclude: [...configDefaults.exclude, "e2e/**"] },
});
