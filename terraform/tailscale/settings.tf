# tailnet 設定のうち、ACL の編集経路だけをこのリポジトリで管理する。
#
# `tailscale_tailnet_settings` は tailnet に 1 つだけのリソースで、ここに書いた
# 属性だけが管理対象になる(書いていない属性は Terraform が触らない)。
# 他の設定(devices_approval_on 等)を足すときも、この 1 つのリソースに追記する。
#
# `acls_externally_managed_on = true` で、管理コンソールからのポリシー編集を
# ブロックする(コンソールは読み取り専用になる)。これは UI のロックであり、
# API 経由の変更(OAuth クライアント / API キー)は止まらない。
# 万一コンソールで手編集された場合も、次回 apply が acl.tf の定義へ戻す。
resource "tailscale_tailnet_settings" "this" {
  acls_externally_managed_on = true
  acls_external_link         = "https://github.com/kuchida1981/u-rei-infra/blob/master/terraform/tailscale/acl.tf"
}
