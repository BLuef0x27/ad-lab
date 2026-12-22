output "hosts" {
  description = "Lab hosts and their static IPs."
  value = {
    dc            = "192.168.56.10"
    win-member    = "192.168.56.11"
    win-wks       = "192.168.56.12"
    linux-domain  = "192.168.56.13"
    linux-outside = "192.168.56.14"
    domain        = var.domain
  }
}

output "windows_enabled" {
  value       = var.windows_server_image != ""
  description = "False until you set windows_server_image / windows_client_image (Linux-only build)."
}
