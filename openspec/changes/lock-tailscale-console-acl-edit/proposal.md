## Why

ACL は Terraform でのみ変更する運用だが、管理コンソールからの手編集は現状ブロックされておらず、うっかり編集すると次回 apply までドリフトする(その間 tests による隔離保証も崩れうる)。Tailscale は tailnet 設定 `acls_externally_managed_on` でコンソールからのポリシー編集を UI 側でブロックできるため、これを Terraform で有効化する。

## What Changes

- `terraform/tailscale/settings.tf` を追加し、`tailscale_tailnet_settings` で `acls_externally_managed_on = true` と、管理元を示す `acls_external_link`(このリポジトリの `acl.tf`)を宣言する。
- README と `acl.tf` のコメントを、コンソールがロックされている前提に更新する。
- OAuth クライアントのスコープは変更しない(Policy File (write) の `PATCH /settings (for policy management only)` で足りる想定。plan / apply で確認する)。

## Capabilities

### Modified Capabilities
- `tailscale-acl-ownership`: 「ポリシー編集の経路」に、コンソールからの編集をブロックする要件を追加する。

## Impact

- **コード**: `terraform/tailscale/settings.tf`(新規)、`terraform/tailscale/acl.tf`(コメントのみ)。
- **ドキュメント**: `README.md`、`tailscale-acl-ownership` spec。
- **注意**: UI のロックのみで、API 経由の変更は止まらない。管理者がコンソールでこの設定を戻せるかは未確認のため、ドリフト検知(plan)と併用する。
