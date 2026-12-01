# Design

## Context

- 現状: `terraform/main`が`google_dns_managed_zone`と10レコードセット(Cloudflareでは1値1レコードで14件)を宣言し、お名前.comのNSはCloud DNSの4台を向く。DNSSEC(DS)・MX・CAAは存在しない(`dig`で確認済み)。
- tfstateはGCS(`kuchida-devel-dns-tfstate`)で、`terraform/main`と`terraform/tailscale`が別prefixで共有する。CIのGCP認証(WIF + `terraform-ci-dns`)もTailscale側が使い続けるため、GCP側の基盤は残す。
- 動機とスコープは`proposal.md`を参照。Cloudflare Tunnelが必要とするのは「ゾーンがCloudflare上にあること」だけで、Tunnel本体はこのchangeに含めない。
- Cloudflareアカウントはこれから作る(未使用の前提)。Terraformで扱う前に、ユーザーの手作業が必要になる。

## Goals / Non-Goals

**Goals:**
- 解決結果を変えずに権威DNSをCloudflareへ移し、レコード管理のIaC・PRレビュー・承認付きapplyを維持する。
- 切替前の突合と、切替後のロールバック手段を確保する。
- ユーザーが迷わず実行できる手作業手順を明示する。

**Non-Goals:**
- レジストラ移管(お名前.comのまま)。
- Cloudflare Tunnel、`cloudflared`、Cloudflare Accessの導入。
- GitHub Pages/n8n/vaultwardenのproxy化、WAF・キャッシュなどCloudflareの付加機能の利用。
- DNSSECの有効化(現状も無効)。tfstateのGCS外への移行。

## Decisions

### D1: full setup(NS全体の委任)を使う
TunnelのCNAMEにはゾーンがCloudflare上にあることが必須。subdomain setupはEnterprise限定、CNAME setup(partial)はBusiness以上のため、Freeで使える方法はfull setupだけ。
代替: サブドメインだけ委任 → 不可。

### D2: Terraformはcloudflareプロバイダ v5系、ゾーンもTerraformで作る
`cloudflare_zone`でゾーンを作り(`account_id`を指定)、レコードは`cloudflare_dns_record`で宣言する。v5ではレコードのTTL・`proxied`・TXTのquoteの扱いがv4と異なるため、実装時に`terraform plan`で確認する。ゾーンはpending状態のままレコードを作れるので、NS切替前に検証できる。
代替: ダッシュボードでゾーンを作りimport → 手作業が増え、再現性が下がる。

### D3: 全レコードをDNS only(proxied = false)にする
GitHub Pagesの証明書発行やHost判定、n8n/vaultwardenのTLS終端・WebSocketを、移行によって変えないため。proxy化の利点(隠蔽・WAF)は今回の目的ではない。Tunnel用レコードを将来足すときだけ`proxied = true`にする。
TXTレコードは`content`にクォートを含める必要があるか(v5の仕様)を、plan差分とdigの両方で確認する。

### D4: 変数とレコード定義の構造は現状を踏襲する
`variables.tf`のIP・TTL・外部サービス値(`n8n_ip`、`vaultwarden_record_ttl`等)はそのまま使い、`dns.tf`の各リソースの`google_dns_record_set`を`cloudflare_dns_record`へ置き換える。他リポジトリ向けの「値更新はこのリポジトリへPR」というREADMEの運用は変えない。
Cloudflareのapex Aは同一名で複数レコードになる(Cloud DNSのrrdatas 1セット→4レコード)ため、`for_each`で展開する。

### D5: 認証はCIにCloudflare APIトークンを追加する
GCP(state用)のWIFは維持し、`CLOUDFLARE_API_TOKEN`をGitHub Secretsに追加して`TF_VAR`または環境変数で渡す。トークンは`Zone:Read`・`DNS:Edit`・`Zone:Edit`(ゾーン作成を含めるため)を、対象アカウントとゾーンに限定して発行する。`terraform-plan.yml`と`terraform-apply.yml`の両方に渡す。
代替: Global API Key → 権限が広すぎるため使わない。

### D6: 2段階のPRで進める
- PR1: Cloudflareのゾーンとレコードを追加する(Cloud DNSはそのまま)。applyしてもまだNSは向いていないので、公開側の挙動は変わらない。
- NS切替(手作業)→伝播確認→安定稼働の確認。
- PR2: `google_dns_*`、`outputs.tf`、bootstrapの`dns.googleapis.com`と`roles/dns.admin`を撤去する。
ロールバックはPR2の前なら、NSを戻すだけで済む。

### D7: 先にCloud DNSのゾーン値をベースラインとして記録する
Terraform宣言の転記ミスを検出するため、`gcloud dns record-sets list`の出力を移行元の真値として保存し、Cloudflare側のdig結果と突合する。突合対象は全レコードセット(apex A/TXT、www/skk/contents/brevo1/brevo2 CNAME、n8n/vaultwarden A、_dmarc TXT)。

## Risks / Trade-offs

- [NS切替から伝播完了までの不整合] → Cloud DNSとCloudflareの内容を完全に一致させてから切り替える。レコードのTTLは3600秒なので、最悪でもその程度の期間で収束する(NS自体のキャッシュはより長く、最大48時間見込む)。
- [レコードの転記ミス、特にTXTのクォートやDKIMのCNAME末尾のドット] → D7の突合を必須ゲートにする。
- [Brevoのドメイン認証・DMARCの一時的な失敗] → 切替後にBrevoのドメイン認証ステータスを確認する。MXがないため受信への影響はない。
- [vaultwardenのTTLが60秒のまま] → Cloudflareの最小TTLは60秒なので問題ない。変更しない。
- [Cloudflareアカウントの乗っ取り・誤操作] → 2FAを必須にし、APIトークンは最小権限・最小スコープにする。ダッシュボードでの手編集は禁止(次回applyで差分が出る)。
- [CIにシークレットが増える] → トークンはGitHub Secretsのみで保持する。ローカルにはplan実行が必要な場合だけ環境変数で渡し、コミットしない。
- [Cloud DNS撤去後に戻せなくなる] → PR2は安定稼働の確認後に出す。レジストラのNS履歴(元のGoogle NS)は記録しておく。

## Migration Plan

### ユーザーが行う手作業(Terraform管理外)

**A. Cloudflareアカウントの準備(Phase 0)**
1. https://dash.cloudflare.com/sign-up でアカウントを作成する(メールアドレス確認まで)。
2. 2要素認証を有効化する(Profile → Authentication)。リカバリーコードを保管する。
3. ダッシュボードの右上や`Account Home`のURLから**アカウントID**を控える。
4. APIトークンを作成する(My Profile → API Tokens → Create Token → Custom token)。
   - Permissions: `Zone / Zone / Edit`、`Zone / DNS / Edit`(Account: Zone作成に必要なら`Account / Account Settings / Read`)。
   - Account Resources: 自分のアカウントのみ。
   - 有効期限は無期限でも可だが、控えを残す。
5. GitHub Secretsに`CLOUDFLARE_API_TOKEN`と`CLOUDFLARE_ACCOUNT_ID`(Variableでも可)を登録する。
6. 確認: `curl -H "Authorization: Bearer $TOKEN" https://api.cloudflare.com/client/v4/user/tokens/verify`が`active`を返す。

**B. NS切替(Phase 2)**
1. 事前確認: PR1がapply済みで、Cloudflareのゾーンが`pending`、Terraformで全レコードが作成済みであること。
2. 割り当てられたネームサーバー2台を控える(Terraform output `cloudflare_name_servers`)。
3. 切替前のスナップショットを保存する(`dig NS u-rei.com`、Cloud DNSの現NS4台の値、お名前.comの現設定のスクリーンショット)。
4. 突合を実行する(`tasks.md`のスクリプト)。全件一致を確認する。
5. お名前.comのネームサーバー設定で「その他のネームサーバーを使う」に、Cloudflareの2台を設定する(Cloud DNSの4台は削除)。
6. 伝播を確認する(`dig NS u-rei.com @8.8.8.8`、`@1.1.1.1`)。Cloudflareのゾーンが`active`になり確認メールが届く。
7. 全サービスを確認する: ブログ、`skk`、`contents`、n8n、vaultwarden、Brevoのドメイン認証。

**C. ロールバック**: お名前.comのNSをCloud DNSの4台(控えた元の値)へ戻す。PR2を出す前であればCloud DNSのゾーンが残っているので、それだけで復旧する。

### 自動化される部分(PR)
- PR1: Cloudflareゾーン・レコード・workflowのトークン受け渡し・outputsを追加。
- PR2: Cloud DNS撤去、bootstrapのAPI・ロール削除(`terraform/bootstrap`は手動apply)、README・`project.md`・specの更新。

## Open Questions

- Cloud DNS撤去までの様子見期間の長さ(目安: 1〜2週間)。安定を確認した時点で決めればよく、実装方針には影響しない。
- Cloudflareのアカウント/ゾーンの`account_id`を変数にするか、GitHub Variableで渡すか。実装時に決める。
