## 1. 実装
- [x] 1.1 `terraform/tailscale/settings.tf` に `tailscale_tailnet_settings` を追加する
- [x] 1.2 README と `acl.tf` のコメントを更新する

## 2. 検証
- [ ] 2.1 PR の plan で `tailscale_tailnet_settings` の作成のみが表示され、既存 OAuth クライアント(Policy File write)で通ることを確認する(403 の場合は `feature_settings` (write) の追加が必要)
- [ ] 2.2 apply 後、管理コンソールで ACL が読み取り専用になり、外部リンクが表示されることを確認する
- [ ] 2.3 apply 後に再度 plan して差分なしであることを確認する
