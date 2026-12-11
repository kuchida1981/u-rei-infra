## ADDED Requirements

### Requirement: 管理コンソールからの ACL 編集のブロック
システムは、`tailscale_tailnet_settings` で `acls_externally_managed_on = true` を宣言し、管理コンソールからの ACL ポリシー編集をブロックしなければならない(SHALL)。あわせて `acls_external_link` に、ACL を管理するこのリポジトリのファイルへのリンクを設定しなければならない(SHALL)。

#### Scenario: コンソールが読み取り専用になる
- **WHEN** 管理者が管理コンソールで ACL ポリシーを編集しようとする
- **THEN** 編集はブロックされ、`acls_external_link` が指す Terraform 定義が管理元として示される

#### Scenario: 設定が Terraform の定義と一致している
- **WHEN** `terraform/tailscale` で `terraform plan` を実行する
- **THEN** `tailscale_tailnet_settings` に差分がなく、`acls_externally_managed_on` が `true` のままである
