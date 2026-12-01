# u-rei.com is a shared domain across five independent repos (n8n-ops,
# vaultwarden-hosting, kuchida1981.github.io, web-skk, u-rei.com-contents). This repo is the
# sole owner of the zone and every record below - see
# openspec/project.md's "DNSレコード所有のポリシー" for why cross-repo
# Terraform coupling was deliberately avoided in favor of this central
# ownership plus manual update PRs.
resource "google_dns_managed_zone" "u_rei_com" {
  project     = var.project_id
  name        = "u-rei-com"
  dns_name    = "${var.domain}."
  description = "u-rei.com - managed centrally by u-rei.com-dns."
}

# apex (u-rei.com) -> GitHub Pages, backing kuchida1981.github.io's user site.
resource "google_dns_record_set" "apex_a" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = google_dns_managed_zone.u_rei_com.dns_name
  type         = "A"
  ttl          = var.record_ttl
  rrdatas      = var.github_pages_ips
}

resource "google_dns_record_set" "www_cname" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "www.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "CNAME"
  ttl          = var.record_ttl
  rrdatas      = [var.github_pages_cname]
}

# skk.u-rei.com actually serves web-skk's GitHub Pages project site; GitHub
# routes by Host header, not by which repo the CNAME target names.
resource "google_dns_record_set" "skk_cname" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "skk.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "CNAME"
  ttl          = var.record_ttl
  rrdatas      = [var.github_pages_cname]
}

# contents.u-rei.com serves u-rei.com-contents GitHub Pages site, hosting
# multi-project static sub-contents (e.g. /matt-cardona-vs-nick-gage-ja-subs/).
resource "google_dns_record_set" "contents_cname" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "contents.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "CNAME"
  ttl          = var.record_ttl
  rrdatas      = [var.github_pages_cname]
}


resource "google_dns_record_set" "n8n_a" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "n8n.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "A"
  ttl          = var.record_ttl
  rrdatas      = [var.n8n_ip]
}

resource "google_dns_record_set" "vaultwarden_a" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "vaultwarden.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "A"
  ttl          = var.vaultwarden_record_ttl
  rrdatas      = [var.vaultwarden_ip]
}

# Brevo DKIM/domain-verification/DMARC records for n8n's outbound mail.
resource "google_dns_record_set" "brevo_dkim1" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "brevo1._domainkey.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "CNAME"
  ttl          = var.record_ttl
  rrdatas      = [var.brevo_dkim1_target]
}

resource "google_dns_record_set" "brevo_dkim2" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "brevo2._domainkey.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "CNAME"
  ttl          = var.record_ttl
  rrdatas      = [var.brevo_dkim2_target]
}

resource "google_dns_record_set" "apex_txt" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = google_dns_managed_zone.u_rei_com.dns_name
  type         = "TXT"
  ttl          = var.record_ttl
  rrdatas = [
    "\"${var.brevo_domain_verification_txt}\"",
    "\"${var.google_site_verification_txt}\"",
  ]
}

resource "google_dns_record_set" "dmarc_txt" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.u_rei_com.name
  name         = "_dmarc.${google_dns_managed_zone.u_rei_com.dns_name}"
  type         = "TXT"
  ttl          = var.record_ttl
  rrdatas      = ["\"${var.dmarc_record}\""]
}

# Cloudflare side of the same zone. These mirror the Cloud DNS records above
# one-to-one and take effect only once お名前.com delegates to Cloudflare; the
# google_dns_* resources stay until then so the NS change can be rolled back.
# Everything is DNS only (proxied = false). Cloudflare stores CNAME targets
# without the trailing dot, and TXT content with its quotes.
resource "cloudflare_zone" "u_rei_com" {
  account = {
    id = var.cloudflare_account_id
  }
  name = var.domain
  type = "full"
}

resource "cloudflare_dns_record" "apex_a" {
  for_each = toset(var.github_pages_ips)

  zone_id = cloudflare_zone.u_rei_com.id
  name    = var.domain
  type    = "A"
  ttl     = var.record_ttl
  content = each.value
  proxied = false
}

resource "cloudflare_dns_record" "github_pages_cname" {
  for_each = toset(["www", "skk", "contents"])

  zone_id = cloudflare_zone.u_rei_com.id
  name    = "${each.key}.${var.domain}"
  type    = "CNAME"
  ttl     = var.record_ttl
  content = trimsuffix(var.github_pages_cname, ".")
  proxied = false
}

resource "cloudflare_dns_record" "n8n_a" {
  zone_id = cloudflare_zone.u_rei_com.id
  name    = "n8n.${var.domain}"
  type    = "A"
  ttl     = var.record_ttl
  content = var.n8n_ip
  proxied = false
}

resource "cloudflare_dns_record" "vaultwarden_a" {
  zone_id = cloudflare_zone.u_rei_com.id
  name    = "vaultwarden.${var.domain}"
  type    = "A"
  ttl     = var.vaultwarden_record_ttl
  content = var.vaultwarden_ip
  proxied = false
}

resource "cloudflare_dns_record" "brevo_dkim" {
  for_each = {
    brevo1 = var.brevo_dkim1_target
    brevo2 = var.brevo_dkim2_target
  }

  zone_id = cloudflare_zone.u_rei_com.id
  name    = "${each.key}._domainkey.${var.domain}"
  type    = "CNAME"
  ttl     = var.record_ttl
  content = trimsuffix(each.value, ".")
  proxied = false
}

resource "cloudflare_dns_record" "apex_txt" {
  for_each = {
    brevo_domain_verification = var.brevo_domain_verification_txt
    google_site_verification  = var.google_site_verification_txt
  }

  zone_id = cloudflare_zone.u_rei_com.id
  name    = var.domain
  type    = "TXT"
  ttl     = var.record_ttl
  content = "\"${each.value}\""
}

resource "cloudflare_dns_record" "dmarc_txt" {
  zone_id = cloudflare_zone.u_rei_com.id
  name    = "_dmarc.${var.domain}"
  type    = "TXT"
  ttl     = var.record_ttl
  content = "\"${var.dmarc_record}\""
}
