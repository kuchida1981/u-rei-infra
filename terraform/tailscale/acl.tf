# WARNING: `tailscale_acl` manages the tailnet's *entire* ACL policy file as a
# single resource - the Tailscale API has no partial-update endpoint, so
# whichever Terraform state applies this resource last wins and overwrites the
# whole file. This repository is the sole owner of this resource for the
# tailnet; vaultwarden-ops and n8n-ops only manage their own
# `tailscale_tailnet_key`, whose tag must already exist in `tagOwners` below
# before that key can be requested.
#
# Adding a new tailnet-connected service therefore means a PR to *this* file
# first, and only then to the service repository. Do not edit the ACL in the
# Tailscale console: the next apply would revert it.
#
# Notable points: (1) the first accept rule is scoped to tailnet members and
# the server tags rather than `*`, so tag:ci-blog-daily-post is deliberately
# NOT a source there and can only reach tag:claude-wrapper-server:18789 via
# the second rule; (2) `ssh` blocks restrict `tailscale ssh` into the
# vaultwarden/n8n tags to the tailnet admin only; (3) `tests` are validated by
# Tailscale on every save, guarding the ci-blog-daily-post isolation.
resource "tailscale_acl" "this" {
  acl = jsonencode({
    tagOwners = {
      "tag:vaultwarden-server"    = ["autogroup:admin"]
      "tag:n8n-server"            = ["autogroup:admin"]
      "tag:claude-wrapper-server" = ["autogroup:admin"]
      "tag:ci-blog-daily-post"    = ["autogroup:admin"]
      "tag:agent-canvas"          = ["autogroup:admin"]
    }
    # Desktop PC (Ubuntu, kosuke-ub) running Ollama on 11434. Note: this node
    # currently carries tag:claude-wrapper-server, so it is not part of
    # autogroup:member.
    hosts = {
      "ollama-desktop" = "100.89.51.62"
    }
    acls = [
      {
        action = "accept"
        src = [
          "autogroup:member",
          "tag:claude-wrapper-server",
        ]
        dst = ["*:*"]
      },
      {
        action = "accept"
        src    = ["tag:ci-blog-daily-post"]
        dst    = ["tag:claude-wrapper-server:18789"]
      },
      # Vaultwarden only pushes its daily backup to the NAS rsync daemon
      # (100.65.90.127 = synology-nas, see vaultwarden-ops nas_backup_host).
      {
        action = "accept"
        src    = ["tag:vaultwarden-server"]
        dst    = ["100.65.90.127:873"]
      },
      # n8n (GCP) only needs Ollama on the desktop PC.
      {
        action = "accept"
        src    = ["tag:n8n-server"]
        dst    = ["ollama-desktop:11434"]
      },
      # agent-canvas runs arbitrary code: it may only reach Ollama, nothing
      # else in the tailnet. It is deliberately NOT a source in the first rule.
      {
        action = "accept"
        src    = ["tag:agent-canvas"]
        dst    = ["ollama-desktop:11434"]
      },
      # Redundant with the member -> *:* rule today; kept explicit so access
      # to the VM survives if that rule is ever narrowed.
      {
        action = "accept"
        src    = ["autogroup:member"]
        dst    = ["tag:agent-canvas:443,22"]
      }
    ]
    ssh = [
      {
        action = "check"
        src    = ["autogroup:admin"]
        dst    = ["tag:vaultwarden-server"]
        users  = ["autogroup:nonroot", "root"]
      },
      {
        action = "check"
        src    = ["autogroup:admin"]
        dst    = ["tag:n8n-server"]
        users  = ["autogroup:nonroot", "root"]
      },
      # Only the admin user `dev`; the `agent` user must never be an SSH target.
      {
        action = "check"
        src    = ["autogroup:admin"]
        dst    = ["tag:agent-canvas"]
        users  = ["dev"]
      }
    ]
    tests = [
      {
        src    = "tag:ci-blog-daily-post"
        accept = ["tag:claude-wrapper-server:18789"]
        deny = [
          "tag:claude-wrapper-server:22",
          "tag:vaultwarden-server:80",
          "100.65.90.127:5000",
        ]
      },
      # agent-canvas isolation: Ollama only. 100.65.90.127 = synology-nas and
      # 100.105.15.36 = macmini (both member-owned devices).
      {
        src    = "tag:agent-canvas"
        accept = ["ollama-desktop:11434"]
        deny = [
          "ollama-desktop:22",
          "ollama-desktop:18789",
          "tag:n8n-server:22",
          "tag:vaultwarden-server:80",
          "tag:vaultwarden-server:443",
          "100.65.90.127:5000",
          "100.105.15.36:22",
          "100.105.15.36:443",
        ]
      },
      # n8n: Ollama only.
      {
        src    = "tag:n8n-server"
        accept = ["ollama-desktop:11434"]
        deny = [
          "ollama-desktop:22",
          "ollama-desktop:18789",
          "tag:vaultwarden-server:80",
          "tag:vaultwarden-server:443",
          "tag:agent-canvas:443",
          "tag:agent-canvas:22",
          "100.65.90.127:5000",
          "100.105.15.36:22",
        ]
      },
      # Vaultwarden: NAS rsync only.
      {
        src    = "tag:vaultwarden-server"
        accept = ["100.65.90.127:873"]
        deny = [
          "100.65.90.127:5000",
          "100.65.90.127:22",
          "ollama-desktop:11434",
          "ollama-desktop:22",
          "tag:n8n-server:22",
          "tag:agent-canvas:443",
          "tag:agent-canvas:22",
          "100.105.15.36:22",
        ]
      },
      # A member device (macmini) can reach the VM on 443 and 22.
      {
        src    = "100.105.15.36"
        accept = ["tag:agent-canvas:443", "tag:agent-canvas:22"]
      }
    ]
  })
}
