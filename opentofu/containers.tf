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
  description   = "dns01 - Primary Technitium DNS server"
  tags          = ["dns", "technitium", "primary"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 1024
    swap      = 512
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    size         = 8
  }

  operating_system {
    # Must exist on var.pve_main_node. List with: pvesm list local --content vztmpl
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst" # CHANGE ME if filename differs
    type             = "debian"
  }

  initialization {
    hostname = "dns01"

    ip_config {
      ipv4 {
        address = "192.168.1.53/24" # CHANGE ME: static IP + subnet prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    # Initial resolver for package installs. Technitium's installer later points
    # the container's /etc/resolv.conf at 127.0.0.1.
    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      # Ansible connects as root with the matching private key.
      keys = [local.ssh_public_key]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  # DNS is infrastructure: start it early on the main node.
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
  vm_id         = 102 # CHANGE ME if needed
  description   = "dns02 - Secondary Technitium DNS server"
  tags          = ["dns", "technitium", "secondary"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 1024
    swap      = 512
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    size         = 8
  }

  operating_system {
    # Must exist on var.pve_secondary_node.
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst" # CHANGE ME if filename differs
    type             = "debian"
  }

  initialization {
    hostname = "dns02"

    ip_config {
      ipv4 {
        address = "192.168.1.54/24" # CHANGE ME: static IP + subnet prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      keys = [local.ssh_public_key]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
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
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    size         = 16
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst" # CHANGE ME if filename differs
    type             = "debian"
  }

  initialization {
    hostname = "pdm01"

    ip_config {
      ipv4 {
        address = "192.168.1.55/24" # CHANGE ME: static IP + subnet prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      keys = [local.ssh_public_key]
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
