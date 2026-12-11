#!/usr/bin/env bash
# terraform plan の結果から tailscale_acl の ACL を取り出し、Tailscale の
# validate API にかけて、ACL 内の tests / sshTests を PR の段階で評価する。
#
# `terraform plan` は tests を評価しない(プロバイダは create / update の直前
# にだけ検証する)ため、そのままだと tests の不整合は承認後の apply で初めて
# 失敗する。このスクリプトはそれを PR の CI へ前倒しする。
#
# 使い方: validate-tailscale-acl.sh <terraform show -json の出力ファイル>
# 環境変数:
#   TAILSCALE_TAILNET / TAILSCALE_OAUTH_CLIENT_ID / TAILSCALE_OAUTH_CLIENT_SECRET
#   TAILSCALE_API_BASE (省略時 https://api.tailscale.com。テスト用)
#
# 判定: validate API は、検証に通ると 200(ボディは `{}`)、失敗すると message を持つ JSON エラーを返す。
set -euo pipefail

plan_json="${1:?usage: $0 <plan.json>}"
api="${TAILSCALE_API_BASE:-https://api.tailscale.com}"
tailnet="${TAILSCALE_TAILNET:?}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# `after.acl` は jsonencode で作った JSON 文字列。no-op の場合も入っている。
jq -er '.resource_changes[]
  | select(.address == "tailscale_acl.this")
  | .change.after.acl' "$plan_json" > "$tmp/acl.json" \
  || { echo "::error::plan から tailscale_acl.this の acl を取り出せなかった(値が unknown か、リソースが無い)"; exit 1; }

echo "tests: $(jq '.tests // [] | length' "$tmp/acl.json"), sshTests: $(jq '.sshTests // [] | length' "$tmp/acl.json")"

# OAuth クライアント資格情報からアクセストークンを得る。
# 認証情報は引数に出さないよう、標準入力(--data @-)で渡す。
token="$(printf 'client_id=%s&client_secret=%s' \
    "$TAILSCALE_OAUTH_CLIENT_ID" "$TAILSCALE_OAUTH_CLIENT_SECRET" \
  | curl -sS --fail-with-body --data @- "$api/api/v2/oauth/token" \
  | jq -er '.access_token')" \
  || { echo "::error::OAuth トークンの取得に失敗した"; exit 1; }
echo "::add-mask::$token"

code="$(curl -sS -o "$tmp/resp.json" -w '%{http_code}' \
  -X POST "$api/api/v2/tailnet/$tailnet/acl/validate" \
  -H "Authorization: Bearer $token" \
  -H 'Content-Type: application/json' \
  --data-binary "@$tmp/acl.json")"

# 成功は HTTP 200 かつ `message` が空。実 API は成功時に空ボディではなく `{}` を
# 返す(tailscale-client-go-v2 の Validate も message の有無で判定している)。
if [ "$code" = "200" ] && [ -z "$(jq -r '.message // empty' "$tmp/resp.json" 2>/dev/null)" ]; then
  echo "ACL validation passed (tests / sshTests を含む)"
  exit 0
fi

echo "::error::ACL validation failed (HTTP $code)"
cat "$tmp/resp.json"; echo
exit 1
