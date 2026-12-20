# =============================================================================
# Shared settings (single source of truth for guest IPs and SSH key)
# =============================================================================
# Keep the IP map in sync with ansible/inventory/hosts.yml.
# =============================================================================

locals {
  # SSH public keys injected into LXC root and Debian/Fedora cloud-init users.
  # Add one entry per key.
  ssh_public_keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICr3zofLys716ODhe1HCEdHIWi//qgac+0vZOirsnJGC jake palmer@DJDPB94",
  ]

  gateway = "192.168.2.1"

  # Static IPv4 address (with /24 prefix) for each guest.
  guest_cidrs = {
    dns01     = "192.168.2.160/24"
    dns02     = "192.168.2.161/24"
    pdm01     = "192.168.2.162/24"
    docker01  = "192.168.2.163/24"
    monitor01 = "192.168.2.164/24"
    nvr01     = "192.168.2.165/24"
    nas01     = "192.168.2.166/24"
    hermes01  = "192.168.2.167/24"
    pbs01     = "192.168.2.168/24"
  }

  # Bare IPv4 addresses (prefix stripped) for outputs and URLs.
  guest_ips = { for name, cidr in local.guest_cidrs : name => split("/", cidr)[0] }
}
