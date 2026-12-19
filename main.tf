# =============================================================================
# OpenTofu + Proxmox learning template
# =============================================================================
# This file creates TWO guests when applied:
#   EXAMPLE 1: a Debian LXC configured for Technitium DNS Server
#   EXAMPLE 2: a Debian 13 VM created from the official Debian cloud image
#
# OpenTofu ONLY creates the infrastructure and injects SSH keys. It does not
# install Technitium. Ansible does that afterwards over SSH (see ansible/).
#
# There is one variable, var.ssh_public_key_path, which defaults to
# ~/.ssh/id_ed25519.pub. That public key is injected into the LXC root account
# and the Debian VM's cloud-init user. Edit the other values marked "CHANGE ME"
# directly in this file, or copy the folder and edit the copy for each new LXC.
#
# Provider connection details come from environment variables, not from code:
#
#   PowerShell:
#     $env:PROXMOX_VE_ENDPOINT  = "https://pve.example.com:8006/"
#     $env:PROXMOX_VE_API_TOKEN = "user@pve!tokenid=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
#     $env:PROXMOX_VE_INSECURE  = "true"   # only for Proxmox's self-signed cert
#
#   Bash:
#     export PROXMOX_VE_ENDPOINT="https://pve.example.com:8006/"
#     export PROXMOX_VE_API_TOKEN="user@pve!tokenid=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
#     export PROXMOX_VE_INSECURE="true"    # only for Proxmox's self-signed cert
#
# Main blocks in this file:
#   terraform {}  -> required OpenTofu/provider versions
#   variable {}   -> input value (the SSH public key path)
#   locals {}     -> reads and trims the public key file once for both guests
#   provider {}   -> how to talk to Proxmox
#   resource {}   -> the object OpenTofu creates (an LXC, a VM, a downloaded file)
#   output {}     -> useful values printed after apply
#
# =============================================================================
# HOW TO USE FEDORA SERVER INSTEAD OF DEBIAN
# =============================================================================
# LXC (the resource in EXAMPLE 1):
#   1. Put a Fedora LXC template on your Proxmox node. Check available names:
#        pveam available --section system | grep fedora
#      Example download (name/version may change):
#        pveam download local fedora-44-default_20260713_amd64.tar.xz
#   2. In operating_system change:
#        type             = "fedora"
#        template_file_id = "local:vztmpl/fedora-44-default_20260713_amd64.tar.xz"
#   3. Run the same Ansible playbook (ansible/playbook.yml). It detects the
#      OS family and installs prerequisites with dnf instead of apt, then runs
#      Technitium's installer. No playbook edit is needed for Fedora.
#
# VM (EXAMPLE 2):
#   Use the Fedora Cloud Base generic qcow2 image (the cloud edition of Fedora
#   Server) and change the cloud-init username from "debian" to "fedora".
#   Example URL at time of writing (check for a newer release):
#     https://download.fedoraproject.org/pub/fedora/linux/releases/44/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-44-1.7.x86_64.qcow2
#   Also update file_name, for example "fedora-44-cloud-base.qcow2".
# =============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.127.0"
    }
  }
}

# The SSH public key that OpenTofu injects into the guests. The matching
# private key stays on your machine and is used later by Ansible over SSH.
variable "ssh_public_key_path" {
  description = "Path to the SSH public key injected into the LXC root account and the Debian VM cloud-init user."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

locals {
  # trimspace removes the trailing newline that public key files normally have.
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
}

# An empty provider block is enough because the PROXMOX_VE_* environment
# variables above supply the endpoint, token, and TLS setting.
provider "proxmox" {}

# =============================================================================
# EXAMPLE 1: Technitium DNS LXC (created when you run tofu apply)
# =============================================================================
resource "proxmox_virtual_environment_container" "technitium" {
  node_name     = "pve" # CHANGE ME: Proxmox node name
  vm_id         = 150   # CHANGE ME: unique container ID in the cluster
  description   = "Technitium DNS Server (managed by OpenTofu)"
  tags          = ["dns", "technitium"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 1024 # MB of RAM
    swap      = 512  # MB of swap
  }

  disk {
    datastore_id = "local-lvm" # CHANGE ME if your storage has another name
    size         = 8           # GB
  }

  operating_system {
    # Debian 13 template already stored on the Proxmox node.
    # List yours with: pvesm list local --content vztmpl
    # Fedora LXC? Use a Fedora template and type = "fedora"; see top comment.
    template_file_id = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "technitium" # CHANGE ME if you want another hostname

    ip_config {
      ipv4 {
        address = "192.168.1.53/24" # CHANGE ME: static IP + subnet prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    # DNS used while Debian and Technitium are being installed. The Technitium
    # installer later points the container's /etc/resolv.conf at 127.0.0.1.
    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      # OpenTofu injects this into /root/.ssh/authorized_keys inside the LXC.
      keys = [local.ssh_public_key]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge has another name
  }

  # Start the container early when the Proxmox node boots.
  startup {
    order      = "1"
    up_delay   = "10"
    down_delay = "30"
  }

  # No connection/provisioner blocks: OpenTofu stops after creating the LXC.
  # Ansible connects afterwards as root over SSH to install Technitium.
}

output "technitium_web_console_url" {
  description = "Open this after Ansible installs Technitium. Initial login is admin / admin; change it immediately."
  value       = "http://192.168.1.53:5380/" # CHANGE ME if you changed the IP above
}

# =============================================================================
# EXAMPLE 2: Debian 13 VM from a cloud image (created by tofu apply)
# =============================================================================
# Before applying, make sure:
#   1. The "Import" content type is enabled on the "local" storage in Proxmox
#      (Datacenter > Storage > local > Edit > Content > check Import).
#   2. You changed the VM's node_name, vm_id, name, IP, and gateway below.
#      IDs and IPs must be unique across the LXC and VM. The SSH public key
#      comes from var.ssh_public_key_path, just like the LXC.
#   3. The "local" storage and "local-lvm" disk storage exist and have enough
#      free space for the downloaded cloud image and the VM disk.
#
# The download_file resource first downloads the Debian cloud image to Proxmox.
# The vm resource then imports that image as scsi0 and customizes the guest with
# cloud-init (hostname/name, login user, SSH key, IP, gateway, DNS).
#
# Debian cloud images default to the login user "debian".
# For Fedora Server, use the Fedora Cloud Base URL and username "fedora".
# =============================================================================

resource "proxmox_download_file" "debian_13_cloud" {
  node_name    = "pve"   # CHANGE ME: Proxmox node name
  datastore_id = "local" # must allow "Import" content
  content_type = "import"
  file_name    = "debian-13-genericcloud-amd64.qcow2"
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

resource "proxmox_virtual_environment_vm" "debian_vm" {
  name            = "debian-vm" # CHANGE ME: VM name (also used as hostname)
  node_name       = "pve"       # CHANGE ME: Proxmox node name
  vm_id           = 200         # CHANGE ME: unique VM ID in the cluster
  description     = "Debian 13 VM (managed by OpenTofu)"
  tags            = ["debian", "vm"]
  started         = true
  on_boot         = true
  stop_on_destroy = true # cloud image has no guest agent, so stop instead of graceful shutdown

  # The Debian cloud image does not include qemu-guest-agent by default.
  agent {
    enabled = false
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES" # modern virtual CPU model recommended by the provider
  }

  memory {
    dedicated = 2048 # MB
    floating  = 2048 # set equal to dedicated to enable memory ballooning
  }

  disk {
    datastore_id = "local-lvm"                              # CHANGE ME if needed
    import_from  = proxmox_download_file.debian_13_cloud.id # cloud image downloaded above
    interface    = "scsi0"
    size         = 20 # GB; grow the imported image to this size
  }

  initialization {
    datastore_id = "local-lvm" # CHANGE ME if cloud-init disk should live elsewhere

    ip_config {
      ipv4 {
        address = "192.168.1.54/24" # CHANGE ME: static IP + prefix
        gateway = "192.168.1.1"     # CHANGE ME: your LAN gateway
      }
    }

    dns {
      servers = ["1.1.1.1", "9.9.9.9"]
    }

    user_account {
      username = "debian" # Fedora Cloud Base image uses "fedora"
      # Cloud-init injects this key for the "debian" user. That user has
      # passwordless sudo, which Ansible can use with become: true.
      keys = [local.ssh_public_key]
    }
  }

  network_device {
    bridge = "vmbr0" # CHANGE ME if your Proxmox bridge has another name
  }

  operating_system {
    type = "l26" # Linux 2.6 - 6.x; correct for both Debian and Fedora
  }

  startup {
    order      = "2"
    up_delay   = "10"
    down_delay = "60"
  }
}
# =============================================================================
# END OF EXAMPLES
# =============================================================================
