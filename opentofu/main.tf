# =============================================================================
# homelabv2 - Proxmox infrastructure (OpenTofu)
# =============================================================================
# Two physical Proxmox VE nodes, one homelab:
#   Main node (64 GB RAM)      -> var.pve_main_node
#     LXC: dns01, pdm01
#     VMs: docker01, nvr01, nas01, hermes01
#   Secondary node (32 GB RAM) -> var.pve_secondary_node
#     LXC: dns02
#     VMs: monitor01, pbs01
#
# OpenTofu only creates the guests, disks, and cloud images. It does NOT install
# any applications. Ansible (../ansible) configures the guests over SSH.
#
# Provider credentials come from environment variables, not from this file:
#   PROXMOX_VE_ENDPOINT  = "https://pve.example.com:8006/"
#   PROXMOX_VE_API_TOKEN = "user@pve!tokenid=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
#   PROXMOX_VE_INSECURE  = "true"   # only for Proxmox's self-signed certificate
#
# Before applying:
#   - Edit the placeholder node names, VM/container IDs, storage names, and ISO
#     filenames marked CHANGE ME. Guest IPs and gateway live in locals.tf.
#   - Enable the "Import" content type on the "local" storage on both nodes so
#     proxmox_download_file can store the cloud images.
#   - Make sure the Debian LXC template exists on both nodes.
#   - For nas01 and pbs01, upload the installer ISOs to "local" first (see
#     vms.tf). Those two VMs are installed manually from the Proxmox console.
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

# Shared settings kept as variables. Guest IPs and the SSH public key are
# centralized in locals.tf; the rest of each guest is written explicitly in
# containers.tf and vms.tf.
variable "pve_main_node" {
  description = "First/main Proxmox node"
  type        = string
  default     = "banana"
}

variable "pve_secondary_node" {
  description = "Second/secondary Proxmox node"
  type        = string
  default     = "strawberry"
}

# Empty provider block: the PROXMOX_VE_* environment variables configure it.
provider "proxmox" {}
