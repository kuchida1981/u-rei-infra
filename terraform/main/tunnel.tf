# n8n-home (自宅 Proxmox 上の n8n) を公開する Cloudflare Tunnel。
# cloudflared (LXC) と n8n (LXC) 自体のインストールは CI/CD 管理外。ここで管理するのは
# トンネル本体・ingress・DNS だけ。リモート管理(config_src = "cloudflare")なので、
# cloudflared 側はトンネルトークン(output n8n_home_tunnel_token)だけで動く。
resource "cloudflare_zero_trust_tunnel_cloudflared" "n8n_home" {
  account_id = var.cloudflare_account_id
  name       = "n8n-home"
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "n8n_home" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.n8n_home.id

  config = {
    ingress = [
      {
        hostname = "${var.n8n_home_subdomain}.${var.domain}"
        service  = var.n8n_home_origin
      },
      {
        service = "http_status:404"
      },
    ]
  }
}

# Tunnel 向けレコードは proxied = true が必須(他のレコードは DNS only)。
resource "cloudflare_dns_record" "n8n_home" {
  zone_id = cloudflare_zone.u_rei_com.id
  name    = "${var.n8n_home_subdomain}.${var.domain}"
  type    = "CNAME"
  ttl     = 1 # proxied のレコードは自動 TTL(1) 固定
  content = "${cloudflare_zero_trust_tunnel_cloudflared.n8n_home.id}.cfargotunnel.com"
  proxied = true
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "n8n_home" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.n8n_home.id
}
