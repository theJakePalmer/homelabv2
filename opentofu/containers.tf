# =============================================================================
# LXC containers
# =============================================================================
# Proxmox VM IDs must be unique across containers and VMs in the same cluster.
# IDs used here: LXCs 101-103, VMs 201-206 (the downloaded cloud images and
# ISO files are files, not guests).
# =============================================================================

# -----------------------------------------------------------------------------
# dns01 - Primary Technitium DNS server (main node)
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_container" "dns01" {
  node_name     = var.pve_main_node
  vm_id         = 101 # CHANGE ME if needed
  description   = "dns01"
  tags          = ["dns", "primary"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  cpu {
    cores = 1
  }

  memory {
    dedicated = 512
    swap      = 512
  }

  disk {
    datastore_id = "local-zfs"
    size         = 4
  }

  operating_system {
    # Must exist on var.pve_main_node. List with: pvesm list local --content vztmpl
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "dns01"

    ip_config {
      ipv4 {
        address = local.guest_cidrs.dns01
        gateway = local.gateway
      }
    }

    # Initial Quad9 resolver for package installs. Technitium's installer later
    # points the container's /etc/resolv.conf at 127.0.0.1.
    dns {
      servers = ["9.9.9.9", "149.112.112.112"]
    }

    user_account {
      # Ansible connects as root with the matching private key.
      keys = local.ssh_public_keys
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  # Get the DNS cooking early
  startup {
    order      = "1"
    up_delay   = "10"
    down_delay = "30"
  }
}

# -----------------------------------------------------------------------------
# dns02 - Secondary Technitium DNS server (secondary node)
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_container" "dns02" {
  node_name     = var.pve_secondary_node
  vm_id         = 102
  description   = "dns02"
  tags          = ["dns", "secondary"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  cpu {
    cores = 1
  }

  memory {
    dedicated = 512
    swap      = 512
  }

  disk {
    datastore_id = "local-zfs"
    size         = 4
  }

  operating_system {
    # Must exist on var.pve_secondary_node. List with: pvesm list local --content vztmpl
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "dns02"

    ip_config {
      ipv4 {
        address = local.guest_cidrs.dns02
        gateway = local.gateway
      }
    }

    dns {
      servers = ["9.9.9.9", "149.112.112.112"]
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  startup {
    order      = "1"
    up_delay   = "10"
    down_delay = "30"
  }
}

# -----------------------------------------------------------------------------
# pdm01 - Proxmox Datacenter Manager (main node)
# -----------------------------------------------------------------------------
# Managed centrally without clustering the two PVE nodes. The web UI is HTTPS
# on port 8443. The Ansible pdm role installs PDM from Proxmox's package repo.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_container" "pdm01" {
  node_name     = var.pve_main_node
  vm_id         = 103 # CHANGE ME if needed
  description   = "pdm01 - Proxmox Datacenter Manager"
  tags          = ["pdm", "management"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  # PDM is a systemd-based Debian service; nesting avoids systemd issues in LXC.
  features {
    nesting = true
  }

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
    swap      = 1024
  }

  disk {
    datastore_id = "local-zfs" # CHANGE ME if your storage ID differs
    size         = 10
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "pdm01"

    ip_config {
      ipv4 {
        address = local.guest_cidrs.pdm01
        gateway = local.gateway
      }
    }

    dns {
      servers = [local.guest_ips.dns01, local.guest_ips.dns02, "9.9.9.9"]
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  startup {
    order      = "2"
    up_delay   = "10"
    down_delay = "60"
  }
}
