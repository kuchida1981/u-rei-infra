# Spec Delta

## MODIFIED Requirements

### Requirement: Terraformによる宣言的レコード管理
システムは、u-rei.comの全DNSレコードをこのリポジトリの`terraform/main`内でTerraformリソースとして宣言的に管理しなければならない(SHALL)。権威DNSはCloudflare上のゾーンとし、ゾーンが稼働した後は、Terraform経由以外の方法(Cloudflareダッシュボードでの手編集を含む)でレコードを作成・変更してはならない(SHALL NOT)。

#### Scenario: 新しいレコードを追加する
- **WHEN** 新しいサブドメインやレコードが必要になる
- **THEN** このリポジトリの`terraform/main`にCloudflareのDNSレコードリソースとして追加され、`terraform apply`経由で反映される

## ADDED Requirements

### Requirement: ネームサーバーのCloudflareへの委任
システムは、レジストラ(お名前.com)に登録するu-rei.comのネームサーバーを、Cloudflareが払い出した2台のみに設定しなければならない(SHALL)。ドメインの登録(レジストラ)自体はお名前.comに残さなければならない(SHALL)。

#### Scenario: 委任が完了している
- **WHEN** `dig NS u-rei.com`を実行する
- **THEN** Cloudflareが払い出した2台のネームサーバーのみが返り、Cloudflare上のゾーンが`active`である

### Requirement: 既存レコードのDNS only維持
システムは、移行前から存在する全レコードをCloudflareのproxy(オレンジクラウド)を使わないDNS onlyで維持しなければならない(SHALL)。TTLは移行前の値(通常3600秒、vaultwardenのAレコードのみ60秒)を維持しなければならない(SHALL)。

#### Scenario: proxyなしで元の値が返る
- **WHEN** `u-rei.com`・`www`・`skk`・`contents`・`n8n`・`vaultwarden`の各ホスト名をdigで問い合わせる
- **THEN** Cloudflareのエッジ用IPではなく、移行前と同じGitHub PagesまたはVMの静的IPが返る

### Requirement: ネームサーバー切替前のレコード突合
システムは、レジストラのネームサーバーを切り替える前に、Cloudflareが払い出したネームサーバーへ直接問い合わせ、全レコードが移行元(Cloud DNS)と一致することを確認しなければならない(SHALL)。

#### Scenario: 突合で不一致がある場合は切り替えない
- **WHEN** Cloudflareのネームサーバーへの`dig`結果が、Cloud DNSの同一レコードの結果と1つでも異なる
- **THEN** ネームサーバーの切替を行わず、Terraformの宣言を修正して再度突合する

### Requirement: 切替後のロールバック可能性の維持
システムは、ネームサーバー切替の完了を確認し一定期間の安定稼働を確認するまで、Cloud DNSのゾーンとレコードを削除してはならない(SHALL NOT)。

#### Scenario: 切替直後に問題が見つかる
- **WHEN** 切替後に解決の不具合が見つかる
- **THEN** レジストラのネームサーバーをCloud DNSのものへ戻すだけで、移行前の状態に復旧できる
