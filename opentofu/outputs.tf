# =============================================================================
# Outputs
# =============================================================================
# All addresses derive from local.guest_cidrs in locals.tf.
# =============================================================================

output "guest_ips" {
  description = "Static IPv4 addresses of all homelab guests."
  value       = local.guest_ips
}

output "technitium_primary_url" {
  description = "Primary Technitium DNS web console. Initial login: admin / admin."
  value       = "http://${local.guest_ips.dns01}:5380/"
}

output "technitium_secondary_url" {
  description = "Secondary Technitium DNS web console. Initial login: admin / admin."
  value       = "http://${local.guest_ips.dns02}:5380/"
}

output "pdm_url" {
  description = "Proxmox Datacenter Manager web interface (HTTPS on port 8443)."
  value       = "https://${local.guest_ips.pdm01}:8443/"
}

output "monitoring_urls" {
  description = "Expected monitoring endpoints once the monitoring role is implemented on monitor01."
  value = {
    grafana      = "http://${local.guest_ips.monitor01}:3000/"
    prometheus   = "http://${local.guest_ips.monitor01}:9090/"
    alertmanager = "http://${local.guest_ips.monitor01}:9093/"
    loki         = "http://${local.guest_ips.monitor01}:3100/"
  }
}
