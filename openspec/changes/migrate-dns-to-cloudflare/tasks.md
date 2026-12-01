# Tasks

`[User]`の付いたタスクは、ユーザー本人がブラウザ等で行う手作業(Terraform・Claudeでは代行できない)。それ以外はClaudeが実装する。詳細な手順と背景は`design.md`の「Migration Plan」を参照。

## 1. Cloudflareアカウントの準備(Phase 0)

- [x] 1.1 [User] Cloudflareのアカウントを作成し、メールアドレスを確認する。確認: ダッシュボード(https://dash.cloudflare.com)にログインできる
- [x] 1.2 [User] 2要素認証を有効化し、リカバリーコードを安全な場所に保管する。確認: Profile → Authenticationで2FAが有効と表示される
- [x] 1.3 [User] アカウントIDを控える。確認: 32桁の16進文字列が手元にある
- [x] 1.4 [User] Custom APIトークンを作成する(権限: `Zone/Zone/Edit`・`Zone/DNS/Edit`、対象: 自分のアカウントのみ)。確認: `curl -H "Authorization: Bearer <token>" https://api.cloudflare.com/client/v4/user/tokens/verify`が`"status":"active"`を返す
- [x] 1.5 [User] GitHub Secretsに`CLOUDFLARE_API_TOKEN`を、SecretsまたはVariablesに`CLOUDFLARE_ACCOUNT_ID`を登録する。確認: リポジトリのSettings → Secrets and variables → Actionsに両方が表示される
- [x] 1.6 [User] お名前.comの現在のNS設定(Google Cloud DNSの4台)を、スクリーンショットとテキストで控える。確認: ロールバック用の控えが手元にある

## 2. ベースラインの記録

- [x] 2.1 Cloud DNSの全レコードセットを`gcloud dns record-sets list --zone u-rei-com --project kuchida-devel`で取得し、スクラッチパッドに保存する。確認: 10レコードセット(apex A/TXT、www/skk/contents/brevo1/brevo2 CNAME、n8n/vaultwarden A、_dmarc TXT)が`dns.tf`の宣言と一致する
- [x] 2.2 突合スクリプト(各レコードを現行NSとCloudflareのNSへdigして差分を出す)を`compare-dns.sh`(このchangeディレクトリ)に作成する。確認: 現行NS同士で比較して差分0件になる

## 3. Terraformの実装(PR1)

- [x] 3.1 `terraform/main/versions.tf`に`cloudflare`プロバイダ(v5系)を追加し、`providers.tf`相当でトークンとアカウントIDを変数経由で受ける。確認: `terraform init`と`terraform validate`が通る
- [x] 3.2 `cloudflare_zone`(`u-rei.com`、Freeプラン)を追加する。確認: `terraform plan`にゾーン作成が表示される
- [x] 3.3 `dns.tf`に既存全レコードを`cloudflare_dns_record`として宣言する(`proxied = false`、TTLは現状値、apex Aは`for_each`で4件、TXTのクォートに注意)。既存の`google_dns_*`は残す。確認: `terraform plan`で追加されるレコードが2.1の一覧と1対1に対応する
- [x] 3.4 `outputs.tf`にCloudflareの割当ネームサーバー(`cloudflare_name_servers`)を追加する。確認: `terraform output`で2台が表示される(apply後)
- [x] 3.5 `terraform-plan.yml`と`terraform-apply.yml`のmainジョブにCloudflareのトークン・アカウントIDを渡す設定を追加する。確認: PRのplanジョブが成功しplanがコメントされる
- [x] 3.6 PR1を作成してplan本文を確認し、masterへマージして`production`環境の承認でapplyする。確認: Cloudflareダッシュボードにゾーンが`Pending Nameserver Update`で作成され、レコードが14件表示される。Cloud DNS側に差分が出ていない

## 4. NS切替(Phase 2)

- [x] 4.1 Cloudflareの割当NS(3.4のoutput)を使って、2.2の突合スクリプトを実行し全件一致を確認する。確認: 差分0件。1件でも差分があれば3.3へ戻り、切替に進まない
- [x] 4.2 [User] お名前.comのネームサーバー設定を、Cloudflareの2台のみに変更する(Google側の4台は削除)。確認: お名前.comの設定画面に2台のみが表示される
- [x] 4.3 伝播を確認する。確認: `dig NS u-rei.com @8.8.8.8`と`@1.1.1.1`がCloudflareの2台を返す。最大48時間待つ
- [x] 4.4 [User] Cloudflareからのメール(ゾーンがactiveになった通知)を確認する。確認: ダッシュボードでゾーンのステータスが`Active`
- [x] 4.5 全サービスの解決・疎通を確認する。確認: ブログ(`u-rei.com`・`www`)、`skk`、`contents`、n8n、vaultwardenにアクセスでき、`dig`の結果が2.1の値と一致する
- [x] 4.6 [User] Brevoのダッシュボードでドメイン認証(DKIM/DMARC)のステータスを確認する。確認: 認証済みと表示される
- [x] 4.7 [User] 問題があった場合はお名前.comのNSを1.6で控えたGoogleの4台へ戻す(ロールバック)。確認: `dig NS u-rei.com`が元の値に戻る(切替後に問題はなく、ロールバックは実施不要だった)

## 5. Cloud DNSの撤去(PR2)

- [ ] 5.1 [User] 切替後に一定期間(目安1〜2週間)問題が出ていないことを確認し、撤去してよいと判断する。確認: 問題なしの判断をClaudeへ伝える
- [ ] 5.2 `dns.tf`から`google_dns_*`を、`outputs.tf`から`name_servers`/`managed_zone_name`を、`variables.tf`・`versions.tf`から不要なGoogleプロバイダ依存(stateバックエンドを除く)を削除する。確認: `terraform plan`が`google_dns_*`の削除のみを表示する
- [ ] 5.3 PR2をマージし`production`承認でapplyする。確認: Cloud DNSのゾーンが削除され、`dig u-rei.com`・全サービスの解決が引き続き正常
- [ ] 5.4 `terraform/bootstrap`から`dns.googleapis.com`と`roles/dns.admin`(`terraform_ci_dns_admin`)を削除し、[User]ローカルから`terraform apply`する。確認: plan差分がその2点のみで、Tailscale側のCI(`terraform-ci-dns`でのGCS認証)が引き続き成功する

## 6. ドキュメントとspecの更新

- [x] 6.1 `README.md`をCloudflare前提に書き換える(概要、構成、レコード追加手順の`cloudflare_dns_record`、Cloudflareトークンの設定、ダッシュボード手編集の禁止)。確認: 記載のコマンド・リソース名が実装と一致する
- [x] 6.2 `openspec/project.md`のTech Stack、Architecture Patterns、DNSレコード所有ポリシー、切替方針、確定リソース名をCloudflare前提に更新する。確認: `Cloud DNS`を指す記述が、移行の経緯と撤去予定の注記だけになっている
- [x] 6.3 `openspec/specs/dns-zone-management/spec.md`のPurposeの「Cloud DNS管理ゾーン」の記述をCloudflareに直接修正する(deltaでは変更できないため)。確認: Purposeがドメイン実体と一致している
- [x] 6.4 `openspec validate migrate-dns-to-cloudflare --strict`が通ることを確認する

## Workflow follow-up

- PR2の適用後、`/opsx:archive`でこのchangeをアーカイブし、deltaをmain specsへ反映する。
- アーカイブ後、`openspec/specs/`の2つのspecに変更が反映されていることを確認する。
