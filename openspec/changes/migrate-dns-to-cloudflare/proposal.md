## Why

自宅のProxmox上のコンテナ/VMをCloudflare Tunnelで公開できるようにしたい。Tunnelの公開ホスト名は`<tunnel-id>.cfargotunnel.com`へのproxied CNAMEとして実現されるため、`u-rei.com`ゾーン自体がCloudflare上(full setup)になければならない。サブドメイン単位の委任(subdomain setup)はEnterprise限定で使えない。公開したい具体的なサービスはまだないが、先にDNSの権威をCloudflareへ移しておくことで、将来Tunnelを追加するときにDNS移行を伴わずに済む。

## What Changes

- `u-rei.com`の権威DNSをGoogle Cloud DNSからCloudflare(Freeプラン)へ移す。レジストラはお名前.comのままで、ネームサーバー設定のみをCloudflare割当の2台へ変更する(レジストラ移管は行わない)。
- `terraform/main`に`cloudflare`プロバイダ(v5系)を追加し、`cloudflare_zone`と既存の全レコード(apex A×4, www/skk/contents CNAME, n8n/vaultwarden A, Brevo DKIM CNAME×2, apex TXT, DMARC TXT)を`cloudflare_dns_record`として宣言する。
- 既存レコードはすべて`proxied = false`(DNS only)とし、移行前後で解決結果と挙動を変えない。n8n/vaultwardenをTunnel化する予定はなく、DNS onlyのまま維持する。
- TTLは現状値を維持する(通常3600秒、vaultwardenのみ60秒)。
- NS切替前に、Cloudflareの割当ネームサーバーへ直接`dig`し、Cloud DNSの全レコードと一致することを検証する。切替後は一定期間Cloud DNSを残してロールバック可能にし、その後`google_dns_*`リソースを撤去する(PRを2本に分ける)。
- tfstateはGCSのまま、CIのGCP認証(WIF)も維持する。Terraform CIに`CLOUDFLARE_API_TOKEN`(GitHub Secrets)を追加する。
- ユーザー(Cloudflareアカウント未使用の前提)向けの手作業手順と確認事項を、`tasks.md`と`design.md`に明記する(アカウント作成、2FA、APIトークン、お名前.comでのNS変更、伝播確認、ロールバック手順)。
- Cloud DNS撤去に伴い、Terraform CI用サービスアカウントからCloud DNS管理権限を外し、`outputs.tf`、README、`openspec/project.md`をCloudflare前提に更新する。
- Cloudflare Tunnel本体(`cloudflared`、Tunnel用CNAME、Accessポリシー)は**このchangeの対象外**。公開したいサービスが決まった時点で別changeとして扱う。

## Capabilities

### New Capabilities
(なし)

### Modified Capabilities
- `dns-zone-management`: 権威DNSの実装がCloud DNSからCloudflareに変わる。レコードの宣言リソースが`google_dns_record_set`から`cloudflare_dns_record`になり、全レコードをDNS only(非proxy)で維持する要件、およびNS切替前の検証・ロールバック可能性の要件を追加する。
- `gcp-project-bootstrap`: GCPはtfstateバケットとWIF認証のみに用途が縮小する。Cloud DNS APIの有効化要件と、CI用サービスアカウントへのCloud DNS管理権限の付与要件を取り除く。

## Impact

- **コード**: `terraform/main/dns.tf`・`variables.tf`・`versions.tf`・`outputs.tf`、`terraform/bootstrap`(Cloud DNS API・IAMロールの削除)、`.github/workflows/terraform-plan.yml`・`terraform-apply.yml`(Cloudflareトークンの受け渡し)。
- **ドキュメント**: `README.md`、`openspec/project.md`、上記2つのspec。
- **外部システム**: Cloudflareアカウント(新規作成)、お名前.comのNS設定(手動、Terraform管理外)。
- **リスク**: NS切替の瞬間から伝播完了までの間、`u-rei.com`を使う全サービス(n8n, vaultwarden, ブログ, web-skk, contents, メール認証)が影響を受けうる。事前のレコード突合と、Cloud DNSを残したロールバックで緩和する。
- **コスト**: Cloudflare Freeプランで無料。Cloud DNS撤去後はゾーン費用も不要になる。
- **他リポジトリ**: n8n-ops、vaultwarden-hosting、web-skk、kuchida1981.github.io、u-rei.com-contentsにコード変更はない。
