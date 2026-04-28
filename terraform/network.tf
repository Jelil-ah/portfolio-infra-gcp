resource "google_compute_network" "vpc" {
  name                    = var.vpc_name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "subnet" {
  name          = "${var.vpc_name}-subnet"
  ip_cidr_range = var.subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
}

resource "google_compute_firewall" "ssh" {
  name    = "${var.vpc_name}-allow-ssh"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  # Open to the world, but the OS only accepts SSH keys (password auth off).
  # Locking this to a /32 of my home IP is the obvious next step.
  source_ranges = ["0.0.0.0/0"]
  target_tags   = [var.vm_name]
}

resource "google_compute_firewall" "web" {
  name    = "${var.vpc_name}-allow-web"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = var.allowed_app_ports
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = [var.vm_name]
}
