# Proposal

## Why

ProxmoxのLXCコンテナ上のサイト(nginx)は、現在LAN内(`http://192.168.10.212/`)でしか閲覧できない。ルーターのポート開放やグローバルIPなしにインターネットへ公開する方法を試したい。権威DNSのCloudflare移行(`migrate-dns-to-cloudflare`)で前提は整っている。

## What Changes

- remotely-managedのCloudflare Tunnelと、その転送設定を`terraform/main`に追加する。
- `demo.u-rei.com`をトンネルへ向けるproxied CNAMEを追加する。
- コンテナに`cloudflared`を導入し、systemdサービスとして常駐させる(手作業を含む)。
- CI用のCloudflare APIトークンに`Account / Cloudflare Tunnel / Edit`権限を追加する(手作業)。
- READMEに、必要な権限、`cloudflared`の導入手順、Cloud DNSへ反映しない例外を追記する。

## Capabilities

### New Capabilities

- `cloudflare-tunnel-publishing`: 自宅内のサービスをCloudflare Tunnel経由で`u-rei.com`のサブドメインに公開する仕組み

### Modified Capabilities

なし。レコードをTerraformで管理する要件は`dns-zone-management`に従う。

## Impact

- コード: `terraform/main/tunnel.tf`(新規)、`README.md`
- 外部: Cloudflareのトンネル1本とDNSレコード1件。既存レコードは変更しない。
- コンテナ: Debian 13 (amd64) に`curl`と`cloudflared`を追加する。
- セキュリティ: `demo.u-rei.com`は認証なしで誰でも閲覧できる。
