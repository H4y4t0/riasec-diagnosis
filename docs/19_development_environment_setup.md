<!--
Project: RIASEC診断
Version: 0.1.0
Updated: 2026-12-11
Status: 将来のPC移行・故障時の再構築用の参考手順（T-038）。現在の開発PCは構築済みで、この手順をやり直す必要はない。
-->
# 19. 開発環境構築手順書（Windows）

- サービス名: RIASEC診断
- 文書バージョン: 0.1.0
- 更新日: 2026-12-11
- 位置づけ: **新しいPCへの移行・PC故障時の再構築用の参考資料**。現在の開発PC（2026-12-11確認）は構築済みであり、T-013/T-038の未完了作業ではない。

## 1. 現在の開発PCの確認結果（2026-12-11）
| 項目 | 確認値 | 判定 |
|---|---|---|
| OS | Windows 11 Home | OK |
| Node.js | v24.18.0 | OK（`package.json`の`engines.node >=22`を満たす。CIはNode 22） |
| npm | 11.16.0 | OK |
| Git | 2.54.0.windows.1 | OK |
| PowerShell | 7.7.0 | OK |
| Visual Studio Code | 1.149.0（`code --version`） | OK |
| `npm ci` | 388パッケージ、脆弱性0件 | OK |
| `npm run lint` / `npm run typecheck` | エラーなし | OK |
| `npm test`（Vitest） | 14ファイル130件pass | OK |
| `npm run build` | 静的出力`out/`（約14MB、419ファイル） | OK |
| `npm run test:e2e`（Playwright、Edge） | 24件pass | OK |

再インストールは不要。以下は新しいPCで同じ環境を再現するときだけ使う。

## 2. 必要なソフトウェア
| ソフトウェア | 要件 | 根拠 |
|---|---|---|
| Windows 11 | 最新の更新を適用 | 開発PCと同じ |
| PowerShell 7 | 7.x | 自律ランナーのスクリプト（`autonomous/*.ps1`）がPowerShell 7前提（docs/16） |
| Git for Windows | 最新版 | Git Bashも同梱 |
| Node.js | **22以上**（LTS推奨。CIは22） | `package.json`の`engines.node: ">=22"`、`.nvmrc`の`22` |
| Visual Studio Code | 最新版 | 任意のエディタでも可 |
| Microsoft Edge | Windows標準 | E2EテストがEdgeを使う（`playwright.config.ts`） |
| Python | 3.12推奨 | `scripts/validate_project.py`（CIと同じ検証） |
| GitHub CLI（`gh`） | 任意 | PR作成・マージのガードスクリプト（docs/16） |
| Claude Code | 最新版 | 自律開発。最低バージョン等は`autonomous/setup-check.ps1`で確認 |

## 3. 導入手順（新しいPCのみ）
1. **Windows Update**を適用する。
2. **PowerShell 7**: `winget install --id Microsoft.PowerShell -e`。`pwsh -v`で7.xを確認。
3. **Git**: `winget install --id Git.Git -e`。`git --version`で確認し、`git config --global user.name` / `user.email`を設定する。
4. **Node.js**: `winget install --id OpenJS.NodeJS.LTS -e`（LTSが22以上であること）。`node -v`と`npm -v`で確認。
5. **VS Code**: `winget install --id Microsoft.VisualStudioCode -e`。統合ターミナルの既定をPowerShell 7にする（設定 `terminal.integrated.defaultProfile.windows` = `PowerShell`）。
6. **Python**: `winget install --id Python.Python.3.12 -e`。
7. **GitHub CLI**（任意）: `winget install --id GitHub.cli -e` → `gh auth login`。
8. **Claude Code**: 公式手順で導入し、サブスクリプションでログインする。`ANTHROPIC_API_KEY`は設定しない（docs/16、`autonomous/setup-check.ps1`が確認する）。

## 4. リポジトリの取得と依存関係
```powershell
git clone https://github.com/H4y4t0/riasec-diagnosis.git C:\work\riasec-diagnosis
cd C:\work\riasec-diagnosis
npm ci
```
- `npm install`ではなく`npm ci`を使う（`package-lock.json`どおりに再現する）。
- 自律ランナーを使う場合は`pwsh -File autonomous/setup-check.ps1`を最初に実行する（docs/16 §15）。

## 5. ローカル起動・検証
| 目的 | コマンド | 備考 |
|---|---|---|
| 開発サーバー | `npm run dev` | http://localhost:3000 |
| Lint | `npm run lint` | |
| 型チェック | `npm run typecheck` | |
| 単体テスト | `npm test` | Vitest |
| 本番ビルド | `npm run build` | `out/`に静的ファイルを出力（Static Export） |
| 本番ビルドの確認 | `node e2e/serve-out.mjs` | http://127.0.0.1:4173 で`out/`を配信 |
| E2E | `npm run test:e2e` | ビルド後に実行。Edgeを使う。Edgeがない環境は`$env:PW_CHANNEL=""; npx playwright install chromium`で同梱Chromiumを使う |
| 文書・方針検証 | `python scripts/validate_project.py` | CIと同じ |

## 6. よくあるエラー
| 症状 | 原因 | 対処 |
|---|---|---|
| `npm ci`が`EBADENGINE`/構文エラー | Node.jsが22未満 | Node.js 22以上（LTS）を入れ直す |
| `npm ci`が`package-lock.json`不一致で失敗 | lockと`package.json`のずれ | 変更者に確認。勝手に`npm install`でlockを更新しない |
| E2Eが「browserType.launch: Chromium distribution 'msedge' is not found」 | Edgeがない | `PW_CHANNEL=""`と`npx playwright install chromium` |
| E2Eがポート4173使用中 | 前回のサーバーが残っている | `Get-NetTCPConnection -LocalPort 4173`で確認して終了 |
| `pwsh`が見つからない | PowerShell 7未導入 | §3の2 |
| Git Bashで`/tmp`のパスが通らない | Windowsのパス変換 | ドライブパス（`C:/...`）を使う |
| ビルド後に画像が出ない | `public/`外に置いた | 公開ファイルは`public/`に置く |
