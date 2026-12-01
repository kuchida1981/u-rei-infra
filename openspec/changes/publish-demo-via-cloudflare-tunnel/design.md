# Design

## Context

- 動機は`proposal.md`を参照。
- コンテナはDebian 13 (amd64)のLXCで、nginxが`0.0.0.0:80`で待ち受ける。`curl`と`cloudflared`は未導入。
- ゾーンはCloudflare Freeプラン。provider v5を使う。applyはCI経由で`production`承認を経る。
- ロールバック用のCloud DNSが残っており、READMEは両方へのレコード反映を求めている。

## Goals / Non-Goals

**Goals:**

- 最小の構成(トンネル1本、ホスト名1つ)でTunnel公開を試せること

**Non-Goals:**

- Cloudflare Accessなどの認証
- LAN内からの`http://192.168.10.212/`の遮断
- コンテナの構築やnginxの設定のIaC化
- `cloudflared`の冗長化

## Decisions

### D1: remotely-managedトンネル(`config_src = "cloudflare"`)
転送設定をTerraformで管理でき、コンテナに必要なのはトークンだけになる。locally-managed(コンテナの`config.yml`)は、設定がリポジトリの外に分かれるため採らない。トンネル名は`proxmox-demo`とする。

### D2: トークンはTerraformで扱わない
`tunnel_secret`を指定せず、data source `cloudflare_zero_trust_tunnel_cloudflared_token`も使わない。いずれも秘密がstateに残るため。トークンはユーザーがダッシュボード(Networking > Tunnels > Install and Run)から取得する。ダッシュボードは参照だけに使い、設定は変えない。

### D3: `cloudflared`はnginxと同じコンテナで動かす
転送先を`http://127.0.0.1:80`にでき、LAN内のIPに依存しない。専用コンテナに分ける案は、公開対象が増えるまで不要。転送設定の末尾には`http_status:404`を置く。

### D4: CNAMEはCloudflare側だけに作る
`<tunnel-id>.cfargotunnel.com`はCloudflareのproxy経由でしか使えないので、`proxied = true`(TTLはauto)とし、Cloud DNSには作らない。READMEの「両方に反映する」の例外として明記する。

### D5: 認証はかけない
公開するのはnginxの初期ページだけで、公開自体を試すことが目的のため。内容を置き換えるときは、公開してよいものかを確認する。

## Risks / Trade-offs

- [APIトークンの権限不足は、planが成功してもapplyで失敗しうる] → マージ前に、トークンの権限をユーザーが確認する。
- [`service install`はトークンをコンテナ内のサービス定義やシェル履歴に残す] → コンテナのroot権限を持つ人を限定し、漏れた疑いがあればトンネルを作り直す。
- [コンテナから外向きの7844番(TCP/UDP)が塞がれていると接続できない] → サービスのログで確認する。
- [移行前のNSがキャッシュに残る間は、`demo`が解決できないリゾルバがある] → `@1.1.1.1`で確認し、期限切れを待つ。
- [NSをCloud DNSへロールバックすると`demo`は使えなくなる] → 試験用なので許容する。
- [`cloudflared`は自動では更新されない前提] → コンテナの`apt upgrade`で更新する。

## Migration Plan

1. APIトークンに権限を追加する。
2. PRのplanを確認し、マージして承認applyする。
3. コンテナに`cloudflared`を導入して接続する。
4. 疎通を確認する。

ロールバック: コンテナで`cloudflared service uninstall`を実行し、PRで`tunnel.tf`を削除してapplyする。接続が残っているとトンネルを削除できないことがあるため、この順にする。転送設定のリソースはTerraformから削除できない(planの警告)ため、applyの後にトンネルと一緒に消えたことをダッシュボードで確認する。
