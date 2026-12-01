# Project Context

## Purpose
u-rei.com ドメインのDNSレコードをTerraformで一元管理するリポジトリ。お名前.comのWeb UIでの手動管理からIaC化し、権威DNSは当初のGoogle Cloud DNSから、Cloudflare Tunnelを使うためにCloudflareへ移行した(2026-12)。

ドメインの登録(レジストラ)はお名前.comに残したまま、権威DNSサーバー(ネームサーバー)の委任先だけをCloudflareにしている。ドメイン移管そのものは行わない。

## Tech Stack
- **IaC**: Terraform
- **DNS Hosting**: Cloudflare Freeプラン (`cloudflare_zone` / `cloudflare_dns_record`、プロバイダv5系)
  - ロールバック用の旧Cloud DNSリソース(`google_dns_*`)は撤去予定で、それまでは両方に同じ値を反映する
- **Cloud Provider**: Google Cloud Platform(n8n-ops・vaultwarden-hostingと共有の既存プロジェクト`kuchida-devel`を使用。新規プロジェクトは作らない)
- **CI/CD**: GitHub Actions (GCPはWorkload Identity Federationでの鍵レス認証、CloudflareはAPIトークン)
- **State Backend**: GCS(このリポジトリ専用のtfstateバケット)

## Project Conventions

### Code Style
- Terraformの記法・命名規則は姉妹リポジトリ(n8n-ops, vaultwarden-hosting)に合わせる。

### Architecture Patterns
- `terraform/bootstrap`: 既存の共有GCPプロジェクト(`kuchida-devel`)上に、このリポジトリ専用のリソース(GitHub Actions用Workload Identity連携、Terraform CI用サービスアカウント、tfstate用GCSバケット)を作成する。プロジェクト自体の作成は行わない。n8n-ops/vaultwarden-hostingのbootstrap構成(リソースの粒度・命名)を踏襲する。
- `terraform/main`: `u-rei.com`のCloudflareゾーンと、配下の全DNSレコードをTerraformリソースとして宣言する。

### DNSレコード所有のポリシー(重要な設計判断)
- このリポジトリが `u-rei.com` ゾーンと**全レコードを一元所有**する。他リポジトリ(n8n-ops, vaultwarden-hosting, web-skk, kuchida1981.github.io)のTerraform/CIはDNSに一切関与しない。
- レコードの値(IPアドレス等)が変わった場合は、当該サービス側リポジトリからこのリポジトリへ手動でtfvars更新のPRを立てる運用とする。cross-repo Terraform data source等による密結合は行わない(姉妹リポジトリがTailscale認証情報などの共有値を、remote state参照ではなく手動コピーで扱っている既存の慣習に合わせる)。

### GCPプロジェクト方針
- n8n-ops・vaultwarden-hostingと**同じ既存の共有GCPプロジェクト`kuchida-devel`を使う**。新規プロジェクトは作成しない。
- リポジトリ間の分離はプロジェクト単位ではなく、リポジトリ専用のWorkload Identity Pool・専用のTerraform CI用サービスアカウント(tfstateバケットの権限。`roles/dns.admin`はCloud DNS撤去時に外す)・専用のtfstate用GCSバケットで行う。これはn8n-ops(`github-actions-pool-n8n` / `terraform-ci-n8n` / `kuchida-devel-n8n-tfstate`)・vaultwarden-hostingが実際に採用している分離パターンそのものである。

#### 確定リソース名(terraform/bootstrap実装済み)
- Workload Identity Pool: `github-actions-pool-dns`
- Terraform CI用サービスアカウント: `terraform-ci-dns@kuchida-devel.iam.gserviceaccount.com`(付与ロール: tfstateバケットへの`roles/storage.objectAdmin`、撤去予定の`roles/dns.admin`)
- tfstate用GCSバケット: `kuchida-devel-dns-tfstate`
- Cloudflareのネームサーバー: `nikon.ns.cloudflare.com` / `tiffany.ns.cloudflare.com`

### レコードの方針
- 既存レコードはすべてDNS only(`proxied = false`)にする。`proxied = true`はCloudflare Tunnel向けレコードで使う。
- Cloudflareダッシュボードでの手編集はしない。

### Testing Strategy
- `terraform plan`によるレビューと、apply後の`dig`による解決確認を検証手段とする。

## Domain Context
`u-rei.com`は以下5つの独立したリポジトリ・サービスに使われる共有ドメイン:
- **n8n-ops**: `n8n.u-rei.com` → GCE VM (n8nワークフロー自動化)
- **vaultwarden-hosting**: `vaultwarden.u-rei.com` → GCE VM (Vaultwarden)
- **kuchida1981.github.io**: apex(`u-rei.com`)・`www.u-rei.com` → GitHub Pages(個人ブログ)
- **web-skk**: `skk.u-rei.com` → GitHub Pages(Project Pages、CNAME先はkuchida1981.github.io)
- **u-rei.com-contents**: `contents.u-rei.com` → GitHub Pages(Project Pages、CNAME先はkuchida1981.github.io)
- メール送信認証(Brevo経由のDKIM/DMARC)はn8nのワークフローからのメール送信に対応する

## Important Constraints
- ネームサーバーの変更は全サービスに同時に影響するため、事前検証を徹底してから一括切替する。
- レジストラ(お名前.com)側の設定は本リポジトリのTerraformでは管理できず、手動作業が必要。

## External Dependencies
- **お名前.com**: ドメインレジストラ。ネームサーバー設定の変更のみ手動で行う。
- **Cloudflare**: 権威DNS。APIトークンはGitHub Secretsで保持する。
- **GitHub Pages**: kuchida1981.github.io・web-skkが使用する固定IP(185.199.108-111.153)・CNAME先。
- **Brevo**: n8nのメール送信サービス。DKIM/DMARCレコードで送信ドメイン認証を行う。
