# cloudflare-tunnel-publishing

## Purpose

自宅内のサービスを、ポート開放なしでCloudflare Tunnel経由でu-rei.comのサブドメインに公開する仕組みを扱う。

## Requirements

### Requirement: demoサイトのHTTPS公開
システムは、Proxmoxのコンテナ上のサイトを`https://demo.u-rei.com`でインターネットに公開しなければならない(SHALL)。ルーターのポート開放を必要としてはならない(SHALL NOT)。

#### Scenario: インターネットから閲覧できる
- **WHEN** LAN外から`https://demo.u-rei.com/`にアクセスする
- **THEN** 有効な証明書で接続でき、コンテナのnginxが返すページが表示される

#### Scenario: コンテナ再起動後も公開が続く
- **WHEN** コンテナを再起動する
- **THEN** 手作業なしで`https://demo.u-rei.com/`が再び閲覧できる

### Requirement: 公開対象の限定
システムは、トンネル経由で`demo.u-rei.com`宛て以外のリクエストを内部のサービスへ転送してはならない(SHALL NOT)。

#### Scenario: 対象外のホスト名
- **WHEN** 転送設定にないホスト名のリクエストがトンネルに届く
- **THEN** 404が返る

### Requirement: トンネル構成のTerraform管理
システムは、トンネル、転送設定、DNSレコードを`terraform/main`で宣言しなければならない(SHALL)。ダッシュボードで作成・変更してはならない(SHALL NOT)。

#### Scenario: 公開設定を変更する
- **WHEN** 公開するホスト名や転送先を変える
- **THEN** Pull Requestでplanを確認し、承認を経たapplyで反映される

### Requirement: トンネルトークンの秘匿
システムは、トンネルトークンをリポジトリ、Terraform state、CIログに含めてはならない(SHALL NOT)。

#### Scenario: コンテナを接続する
- **WHEN** `cloudflared`をトンネルに接続する
- **THEN** ユーザーがダッシュボードから取得したトークンを、コンテナ上で直接指定する

### Requirement: 既存レコードへの非影響
システムは、公開の追加によって既存のDNSレコードを変更してはならない(SHALL NOT)。

#### Scenario: planの確認
- **WHEN** 追加のPull Requestでplanを実行する
- **THEN** 差分はトンネル関連の追加だけで、変更と削除は0件である
