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
# Tailscale console: the console is locked read-only via
# `acls_externally_managed_on` (see settings.tf), and the next apply would
# revert any edit that gets through.
#
# Notable points: (1) only tailnet members get `*:*`; every tag reaches just
# the destinations its service needs (n8n and agent-canvas: Ollama,
# vaultwarden: the NAS rsync daemon); (2) `ssh` blocks restrict
# `tailscale ssh` into the tagged servers to the tailnet admin only; (3)
# `tests` are validated by Tailscale on every save, guarding that isolation.
resource "tailscale_acl" "this" {
  acl = jsonencode({
    tagOwners = {
      "tag:vaultwarden-server" = ["autogroup:admin"]
      "tag:n8n-server"         = ["autogroup:admin"]
      "tag:agent-canvas"       = ["autogroup:admin"]
      "tag:misc"               = ["autogroup:admin"]
    }
    # Desktop PC (Ubuntu, kosuke-ub) running Ollama on 11434.
    hosts = {
      "ollama-desktop" = "100.89.51.62"
    }
    acls = [
      {
        action = "accept"
        src    = ["autogroup:member"]
        dst    = ["*:*"]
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
      },
      # Redundant with the member -> *:* rule today; kept explicit so access
      # to misc's VOICEVOX Engine (TCP 50021) survives if that rule is ever narrowed.
      {
        action = "accept"
        src    = ["autogroup:member"]
        dst    = ["tag:misc:50021"]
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
      },
      # Member devices may SSH into misc only as `kosuke`.
      {
        action = "check"
        src    = ["autogroup:member"]
        dst    = ["tag:misc"]
        users  = ["kosuke"]
      }
    ]
    tests = [
      # agent-canvas isolation: Ollama only. 100.65.90.127 = synology-nas and
      # 100.105.15.36 = macmini (both member-owned devices).
      {
        src    = "tag:agent-canvas"
        accept = ["ollama-desktop:11434"]
        deny = [
          "ollama-desktop:11434",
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
      },
      # misc: no outbound access to other nodes in the tailnet.
      {
        src = "tag:misc"
        deny = [
          "ollama-desktop:11434",
          "ollama-desktop:22",
          "tag:n8n-server:22",
          "tag:vaultwarden-server:80",
          "tag:vaultwarden-server:443",
          "tag:agent-canvas:443",
          "tag:agent-canvas:22",
          "100.65.90.127:5000",
          "100.65.90.127:873",
          "100.105.15.36:22",
        ]
      },
      # A member device (macmini) can reach misc's VOICEVOX Engine on 50021.
      {
        src    = "100.105.15.36"
        accept = ["tag:misc:50021"]
      }
    ]
    sshTests = [
      {
        src   = "100.105.15.36"
        dst   = ["tag:misc"]
        check = ["kosuke"]
        deny  = ["root", "dev"]
      }
    ]
  })
}
