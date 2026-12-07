CLI実行ログの出力先。ログは機密情報が混入する可能性があるためGit管理外とし、必要時のみローカルで確認する。
`.autonomous-dev/logs/*`は`.gitignore`対象（このREADMEのみ管理）。ランナーのログ更新はworktreeのclean判定に影響しない（ADR-011）。
