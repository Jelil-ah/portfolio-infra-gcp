variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "GCP region"
  type        = string
  default     = "europe-west1"
}

variable "zone" {
  description = "GCP zone"
  type        = string
  default     = "europe-west1-b"
}

variable "vm_name" {
  description = "Compute instance name"
  type        = string
  default     = "adss-server"
}

variable "machine_type" {
  description = "GCE machine type"
  type        = string
  default     = "e2-small"
}

variable "disk_size_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 20
}

variable "vpc_name" {
  description = "VPC network name"
  type        = string
  default     = "adss-vpc"
}

variable "subnet_cidr" {
  description = "Subnet CIDR range"
  type        = string
  default     = "10.0.1.0/24"
}

variable "ssh_user" {
  description = "Linux user for SSH access"
  type        = string
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key on local machine"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "allowed_app_ports" {
  description = "TCP ports exposed to the internet"
  type        = list(string)
  default     = ["80", "443", "8080"]
}
