# =============================================================================
# Virtual machines and installer images
# =============================================================================
# Cloud-init VMs: docker01, monitor01, nvr01 (Debian 13), hermes01 (Fedora 44).
# ISO VMs: nas01 (OpenMediaVault) and pbs01 (Proxmox Backup Server) are created
# as blank disks with installer ISOs attached. Install those two manually in
# the Proxmox console, then add your SSH key before running their Ansible roles.
#
# "local" storage is assumed NOT to be shared between nodes, so the Debian
# cloud image is downloaded separately on the main and secondary nodes.
# Enable "Import" content on "local" on both nodes first.
# =============================================================================

# -----------------------------------------------------------------------------
# Downloaded cloud images
# -----------------------------------------------------------------------------
resource "proxmox_download_file" "debian_13_cloud_main" {
  node_name    = var.pve_main_node
  datastore_id = "local" # must allow "Import" content
  content_type = "import"
  file_name    = "debian-13-genericcloud-amd64.qcow2"
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

resource "proxmox_download_file" "debian_13_cloud_secondary" {
  node_name    = var.pve_secondary_node
  datastore_id = "local" # must allow "Import" content
  content_type = "import"
  file_name    = "debian-13-genericcloud-amd64.qcow2"
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

resource "proxmox_download_file" "fedora_44_cloud_main" {
  node_name    = var.pve_main_node
  datastore_id = "local" # must allow "Import" content
  content_type = "import"
  file_name    = "fedora-44-cloud-base-generic.qcow2"
  # Check for a newer Fedora release/version if this URL stops working.
  url = "https://download.fedoraproject.org/pub/fedora/linux/releases/44/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-44-1.7.x86_64.qcow2"
}

# -----------------------------------------------------------------------------
# docker01 - General-purpose Docker applications (main node, Debian 13)
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "docker01" {
  name            = "docker01" # also the cloud-init hostname
  node_name       = var.pve_main_node
  vm_id           = 201 # CHANGE ME if needed
  description     = "docker01 - General-purpose Docker applications"
  tags            = ["docker", "debian"]
  started         = true
  on_boot         = true
  stop_on_destroy = true # cloud image has no qemu-guest-agent yet
  boot_order      = ["scsi0"]

  agent {
    enabled = false
  }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
    floating  = 8192
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    import_from  = proxmox_download_file.debian_13_cloud_main.id
    interface    = "scsi0"
    size         = 100 # GB; adjust for your containers/volumes
  }

  initialization {
    datastore_id = "local-lvm"

    ip_config {
      ipv4 {
        address = "192.168.1.60/24" # CHANGE ME: static IP + prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      username = "debian"
      keys     = [local.ssh_public_key]
    }
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26"
  }

  startup {
    order      = "3"
    up_delay   = "10"
    down_delay = "120"
  }
}

# -----------------------------------------------------------------------------
# monitor01 - Grafana, Prometheus, Loki, Alertmanager (SECONDARY node, Debian 13)
# -----------------------------------------------------------------------------
# The monitoring stack lives on the secondary node. It uses the Debian cloud
# image downloaded to var.pve_secondary_node above.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "monitor01" {
  name            = "monitor01" # also the cloud-init hostname
  node_name       = var.pve_secondary_node
  vm_id           = 202 # CHANGE ME if needed
  description     = "monitor01 - Grafana, Prometheus, Loki, alerting"
  tags            = ["monitoring", "debian"]
  started         = true
  on_boot         = true
  stop_on_destroy = true # cloud image has no qemu-guest-agent yet
  boot_order      = ["scsi0"]

  agent {
    enabled = false
  }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
    floating  = 8192
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    import_from  = proxmox_download_file.debian_13_cloud_secondary.id
    interface    = "scsi0"
    size         = 100 # GB; Prometheus/Loki retention can grow into this
  }

  initialization {
    datastore_id = "local-lvm"

    ip_config {
      ipv4 {
        address = "192.168.1.61/24" # CHANGE ME: static IP + prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      username = "debian"
      keys     = [local.ssh_public_key]
    }
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26"
  }

  startup {
    order      = "2"
    up_delay   = "10"
    down_delay = "120"
  }
}

# -----------------------------------------------------------------------------
# nvr01 - Frigate camera recording and object detection (main node, Debian 13)
# -----------------------------------------------------------------------------
# TODO: for hardware-accelerated detection, add iGPU (/dev/dri) or USB Coral
# passthrough once the hardware mapping is known. scsi1 is a placeholder
# recordings disk; change its size or move recordings to nas01 later.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "nvr01" {
  name            = "nvr01" # also the cloud-init hostname
  node_name       = var.pve_main_node
  vm_id           = 203 # CHANGE ME if needed
  description     = "nvr01 - Frigate security camera NVR"
  tags            = ["frigate", "nvr", "debian"]
  started         = true
  on_boot         = true
  stop_on_destroy = true # cloud image has no qemu-guest-agent yet
  boot_order      = ["scsi0"]

  agent {
    enabled = false
  }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
    floating  = 8192
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    import_from  = proxmox_download_file.debian_13_cloud_main.id
    interface    = "scsi0"
    size         = 100 # GB OS and Frigate application data
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME: dedicated recordings storage
    interface    = "scsi1"
    size         = 500 # GB placeholder for camera recordings
  }

  initialization {
    datastore_id = "local-lvm"

    ip_config {
      ipv4 {
        address = "192.168.1.62/24" # CHANGE ME: static IP + prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      username = "debian"
      keys     = [local.ssh_public_key]
    }
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26"
  }

  startup {
    order      = "5"
    up_delay   = "10"
    down_delay = "120"
  }
}

# -----------------------------------------------------------------------------
# nas01 - OpenMediaVault NAS with HBA passthrough (main node, MANUAL ISO INSTALL)
# -----------------------------------------------------------------------------
# Blank 32 GB disk + installer ISO attached. After tofu apply, open the Proxmox
# console for nas01 and install OpenMediaVault from the ISO. The HBA passthrough
# is commented out until you create a PCI mapping (or supply a PCI ID) and can
# pass the two 6 TB HDDs through to this VM.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "nas01" {
  name            = "nas01"
  node_name       = var.pve_main_node
  vm_id           = 204 # CHANGE ME if needed
  description     = "nas01 - OpenMediaVault NAS (manual ISO install, HBA passthrough)"
  tags            = ["nas", "openmediavault", "storage"]
  started         = true
  on_boot         = true
  stop_on_destroy = true
  boot_order      = ["scsi0", "ide3"] # try installed disk first, then installer ISO

  agent {
    enabled = false
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
    floating  = 4096
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    interface    = "scsi0"
    size         = 32 # GB OS disk; the 6 TB data disks come through the HBA
  }

  # CHANGE ME: upload openmediavault_8.3.1-amd64.iso (or your version) to the
  # "local" ISO storage on var.pve_main_node, or change this file_id to match.
  cdrom {
    file_id   = "local:iso/openmediavault_8.3.1-amd64.iso"
    interface = "ide3"
  }

  # HBA passthrough for the two 6 TB HDDs.
  # Create a PCI mapping named "nas01-hba" in Proxmox (Datacenter > Mapping >
  # PCI) for the HBA, then uncomment this block. Using "id" instead of
  # "mapping" requires root@pam username/password auth rather than an API token.
  # hostpci {
  #   device  = "hostpci0"
  #   mapping = "nas01-hba"
  #   pcie    = true
  #   rombar  = true
  # }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26"
  }

  startup {
    order      = "4"
    up_delay   = "10"
    down_delay = "120"
  }
}

# -----------------------------------------------------------------------------
# hermes01 - Hermes AI agent with read-only MCP access (main node, Fedora 44)
# -----------------------------------------------------------------------------
# Built from the Fedora Cloud Base image with cloud-init login user "fedora".
# Keep MCP credentials read-only; connect it only to read-only infrastructure
# endpoints/tokens.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "hermes01" {
  name            = "hermes01" # also the cloud-init hostname
  node_name       = var.pve_main_node
  vm_id           = 205 # CHANGE ME if needed
  description     = "hermes01 - Hermes AI agent (read-only MCP access)"
  tags            = ["hermes", "ai", "fedora"]
  started         = true
  on_boot         = true
  stop_on_destroy = true # cloud image has no qemu-guest-agent yet
  boot_order      = ["scsi0"]

  agent {
    enabled = false
  }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
    floating  = 8192
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    import_from  = proxmox_download_file.fedora_44_cloud_main.id
    interface    = "scsi0"
    size         = 64 # GB
  }

  initialization {
    datastore_id = "local-lvm"

    ip_config {
      ipv4 {
        address = "192.168.1.64/24" # CHANGE ME: static IP + prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      username = "fedora" # Fedora Cloud Base default user
      keys     = [local.ssh_public_key]
    }
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26" # Linux 2.6 - 6.x; used for both Debian and Fedora
  }

  startup {
    order      = "6"
    up_delay   = "10"
    down_delay = "120"
  }
}

# -----------------------------------------------------------------------------
# pbs01 - Proxmox Backup Server (SECONDARY node, MANUAL ISO INSTALL)
# -----------------------------------------------------------------------------
# Blank disks + installer ISO attached. After tofu apply, open the Proxmox
# console for pbs01 and install Proxmox Backup Server. scsi1 is the placeholder
# backup datastore disk; adjust its size/storage to match your backup capacity.
# -----------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "pbs01" {
  name            = "pbs01"
  node_name       = var.pve_secondary_node
  vm_id           = 206 # CHANGE ME if needed
  description     = "pbs01 - Proxmox Backup Server (manual ISO install)"
  tags            = ["pbs", "backup"]
  started         = true
  on_boot         = true
  stop_on_destroy = true
  boot_order      = ["scsi0", "ide3"] # installed disk first, then installer ISO

  agent {
    enabled = false
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
    floating  = 4096
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage ID differs
    interface    = "scsi0"
    size         = 32 # GB operating system disk
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME: dedicated backup datastore storage
    interface    = "scsi1"
    size         = 500 # GB placeholder for backups
  }

  # CHANGE ME: upload proxmox-backup-server_4.2-1.iso (or your version) to the
  # "local" ISO storage on var.pve_secondary_node, or change this file_id.
  cdrom {
    file_id   = "local:iso/proxmox-backup-server_4.2-1.iso"
    interface = "ide3"
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge differs
  }

  operating_system {
    type = "l26"
  }

  startup {
    order      = "3"
    up_delay   = "10"
    down_delay = "120"
  }
}
