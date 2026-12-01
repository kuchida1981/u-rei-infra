# Tasks

`[User]`の付いたタスクは、ユーザー本人が行う手作業。背景と判断は`design.md`を参照。

## 1. 準備

- [x] 1.1 [User] CI用のCloudflare APIトークンに`Account / Cloudflare Tunnel / Edit`を追加する(既存の権限は残す)。確認: トークンの権限一覧にZone・DNS・Cloudflare Tunnelの3つが表示される

## 2. Terraformとドキュメント

- [x] 2.1 `terraform/main/tunnel.tf`にトンネル、転送設定、proxied CNAMEを追加する。確認: `terraform validate`と`terraform fmt -check`が通る
- [x] 2.2 READMEにトークンの権限、`cloudflared`の導入と撤去の手順、Cloud DNSへ反映しない例外を追記する。確認: 記載のリソース名が実装と一致する
- [x] 2.3 PRを作り、planを確認する。確認: 追加3件、変更0件、削除0件
- [x] 2.4 [User] PRをマージし、`production`のapplyを承認する。確認: Terraform Applyが成功する

## 3. コンテナの接続

- [x] 3.1 コンテナに`curl`と、公式aptリポジトリ(pkg.cloudflare.com)の`cloudflared`を導入する。確認: `cloudflared --version`が表示される
- [x] 3.2 [User] ダッシュボードのトークンを使い、コンテナ上で`cloudflared service install <TOKEN>`を実行する(トークンはチャットに貼らない)。確認: `systemctl is-active cloudflared`が`active`で、トンネルが`Healthy`

## 4. 疎通確認

- [x] 4.1 `https://demo.u-rei.com/`を確認する。確認: `dig demo.u-rei.com @1.1.1.1`が解決し、LAN外の回線でnginxのページが表示される(結果: ユーザーが閲覧できたことを確認)
- [x] 4.2 コンテナを再起動する。確認: 手作業なしで再び表示される(結果: 再起動後、cloudflaredとnginxがactive。直後の1回は530、その後は200が6回続いた)

## Workflow follow-up

- 全タスク完了後、`/opsx:archive`でアーカイブする。
