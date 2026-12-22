variable "libvirt_uri" {
  description = "libvirt connection URI"
  type        = string
  default     = "qemu:///system"
}

variable "pool_path" {
  description = "Directory for the lab storage pool (must be writable by libvirt)"
  type        = string
  default     = "/var/lib/libvirt/images/adlab"
}

variable "domain" {
  description = "AD domain / DNS domain"
  type        = string
  default     = "cyberloop.local"
}

variable "network_mode" {
  description = "libvirt network mode. 'nat' to build (package installs need egress), then switch to 'none' to isolate — see README."
  type        = string
  default     = "nat"
}

variable "ubuntu_cloud_image" {
  description = "Path or URL to an Ubuntu 22.04 cloud qcow2 (jammy-server-cloudimg-amd64.img)"
  type        = string
  default     = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
}

variable "windows_server_image" {
  description = "Path to a prepared Windows Server 2022 qcow2 base (see README). Empty string skips all Windows VMs so you can bring up Linux first."
  type        = string
  default     = ""
}

variable "windows_client_image" {
  description = "Path to a prepared Windows 10/11 qcow2 base (see README)."
  type        = string
  default     = ""
}
