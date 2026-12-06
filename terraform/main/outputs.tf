output "managed_zone_name" {
  description = "Cloud DNS managed zone resource name."
  value       = google_dns_managed_zone.u_rei_com.name
}

output "name_servers" {
  description = "Nameservers Cloud DNS assigned to this zone. Set these at お名前.com during cutover (tasks.md 4.1)."
  value       = google_dns_managed_zone.u_rei_com.name_servers
}

output "cloudflare_name_servers" {
  description = "Nameservers Cloudflare assigned to this zone. Set these at お名前.com during cutover."
  value       = cloudflare_zone.u_rei_com.name_servers
}

output "n8n_home_tunnel_id" {
  description = "Tunnel ID of the n8n-home Cloudflare Tunnel."
  value       = cloudflare_zero_trust_tunnel_cloudflared.n8n_home.id
}

output "n8n_home_tunnel_token" {
  description = "Token for `cloudflared service install <token>` on the cloudflared LXC. Read with `terraform output -raw n8n_home_tunnel_token`."
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.n8n_home.token
  sensitive   = true
}
