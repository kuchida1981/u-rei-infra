# demo.u-rei.com: publishes the nginx running on a Proxmox LXC through
# Cloudflare Tunnel. cloudflared runs in that same container.
#
# The tunnel token is a secret and is deliberately not handled by Terraform
# (no tunnel_secret, no token data source), so it never lands in state.
resource "cloudflare_zero_trust_tunnel_cloudflared" "proxmox_demo" {
  account_id = var.cloudflare_account_id
  name       = "proxmox-demo"
  config_src = "cloudflare" # remotely managed: ingress is declared below
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "proxmox_demo" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.proxmox_demo.id

  config = {
    ingress = [
      {
        hostname = "demo.${var.domain}"
        service  = "http://127.0.0.1:80"
      },
      # Mandatory catch-all: anything else is not forwarded.
      {
        service = "http_status:404"
      },
    ]
  }
}

# Cloudflare only, with no Cloud DNS counterpart: a cfargotunnel.com target
# works only through Cloudflare's proxy.
resource "cloudflare_dns_record" "demo_cname" {
  zone_id = cloudflare_zone.u_rei_com.id
  name    = "demo.${var.domain}"
  type    = "CNAME"
  ttl     = 1 # "auto", required when proxied
  content = "${cloudflare_zero_trust_tunnel_cloudflared.proxmox_demo.id}.cfargotunnel.com"
  proxied = true
}
