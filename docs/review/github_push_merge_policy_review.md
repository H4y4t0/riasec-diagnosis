<!-- Project: RIASEC診断 / Version: 0.6.1-draft / Updated: 2026-12-07 -->
# GitHub push・main merge運用レビュー

## 判定
条件付きPASS（設定・スクリプト・CI雛形を作成）。Windows PowerShell 7実機試験および実GitHubリポジトリでのpush/PR/mergeテストは未実施。

## 許可する操作
- `autonomous/*`へのpush
- `main`をbaseとするPull Requestの作成/再利用
- required `quality` check通過後のPR squash merge

## 継続して禁止する操作
- mainへの直接push
- force push / remote branch deletion
- 直接git merge / 直接gh pr merge
- `gh pr merge --admin`等による保護回避
- Azure本番デプロイ・課金変更

## 実装上のガード
- push wrapperはブランチprefix、clean worktree、GitHub remote、default branch、祖先関係、秘密ファイル/ログ等を確認する。
- merge wrapperはPR base/head/state/draft/mergeable/head SHA、required checksを確認し、pendingのCLI exit code 8を許容して再確認する。CIがない/required checkがない/失敗ならmergeを拒否する。
- mergeは`--squash --match-head-commit`のみ。merge後はローカルmainをfast-forwardで更新する。
- `.claude/settings.json`でBash/PowerShell両方の直接push/mergeをdenyし、2つのwrapperだけallowする。PowerShellツールを明示的に有効化する。

## GitHub側の必須初期設定
- main branch protection / rulesetでPR必須、required status check `quality`、force push禁止、branch deletion禁止。
- 人間の必須Approveを設定すると自動mergeは停止する。
- GitHub Freeのprivate repoではprotected branches/rulesetsを使えず、Pro/Team/Enterpriseが必要。公開化・課金変更は利用者判断。利用できない場合、required checkが検出されないためwrapperはmergeしない。

## 未実施
- GitHubへの実push、PR作成、main merge、Azureデプロイは実行していない。
- PowerShell 7での構文/スモークテストは実施していない（この実行環境にpwshがない）。


## 追補レビュー（2026-12-07 / v0.6.1）
- ユーザーの明示許可に基づく現行方針は、`autonomous/*` push、PR作成/更新、required `quality`通過後のPR経由main squash merge。
- `docs/WORKFLOW.md`の旧「push/merge禁止」記述を修正し、`.autonomous-dev/DECISIONS.md`の旧判断MU-D013を履歴化、MU-D014を現行判断として追加。
- GitHub CLIの公式仕様で`gh pr checks --required --json name,bucket`、pending時のexit code 8、および`gh pr view --json mergeCommit/headRefOid/mergedAt`のJSON fieldsを再確認。
- GitHub branch protectionの利用可能プランを公式資料で確認。public repoはFree、private repoはPro/Team/Enterpriseが対象。
- Windows PowerShell 7での構文/実機GitHub操作は未実施。実際のpush/mergeは行っていない。
- 判定: 文書の旧ルール矛盾は修正。実運用開始はGH-SETUP-001（repo初期化・gh auth・branch protection）解消後。
