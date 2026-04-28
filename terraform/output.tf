output "server_ip" {
  description = "Public IP of the app server"
  value       = google_compute_instance.app_server.network_interface[0].access_config[0].nat_ip
}

output "server_name" {
  description = "VM instance name"
  value       = google_compute_instance.app_server.name
}

output "ssh_command" {
  description = "Ready-to-run SSH command"
  value       = "ssh ${var.ssh_user}@${google_compute_instance.app_server.network_interface[0].access_config[0].nat_ip}"
}
