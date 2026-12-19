# =============================================================================
# Outputs
# =============================================================================
# Keep the literal IPs below in sync with containers.tf and vms.tf if you edit
# the placeholder addresses in this first-pass layout.
# =============================================================================

output "guest_ips" {
  description = "Static IPv4 addresses of all homelab guests."
  value = {
    dns01     = "192.168.1.53"
    dns02     = "192.168.1.54"
    pdm01     = "192.168.1.55"
    docker01  = "192.168.1.60"
    monitor01 = "192.168.1.61"
    nvr01     = "192.168.1.62"
    nas01     = "192.168.1.63"
    hermes01  = "192.168.1.64"
    pbs01     = "192.168.1.65"
  }
}

output "technitium_primary_url" {
  description = "Primary Technitium DNS web console. Initial login: admin / admin."
  value       = "http://192.168.1.53:5380/"
}

output "technitium_secondary_url" {
  description = "Secondary Technitium DNS web console. Initial login: admin / admin."
  value       = "http://192.168.1.54:5380/"
}

output "pdm_url" {
  description = "Proxmox Datacenter Manager web interface (HTTPS on port 8443)."
  value       = "https://192.168.1.55:8443/"
}

output "monitoring_urls" {
  description = "Expected monitoring endpoints once the monitoring role is implemented on monitor01."
  value = {
    grafana      = "http://192.168.1.61:3000/"
    prometheus   = "http://192.168.1.61:9090/"
    alertmanager = "http://192.168.1.61:9093/"
    loki         = "http://192.168.1.61:3100/"
  }
}
