# AD Lab — libvirt/KVM backend (local, $0, faster than VirtualBox).
# Shares the provisioning in ../../scripts/. Linux VMs are fully provisioned via
# cloud-init here; Windows VMs are created from a prepared qcow2 base image (see
# README.md "Preparing the Windows images") because libvirt has no Vagrant-style
# WinRM provisioner — Windows provisioning is baked into the image's firstboot.
#
# LAB ONLY. Deliberately vulnerable. See ../../SECURITY.md. The network is NAT for
# buildability (package installs); isolate it after the build (README "Isolate").

terraform {
  required_version = ">= 1.5"
  required_providers {
    libvirt = { source = "dmacvicar/libvirt", version = "0.8.3" }
  }
}

provider "libvirt" {
  uri = var.libvirt_uri
}

resource "libvirt_pool" "adlab" {
  name = "adlab"
  type = "dir"
  target { path = var.pool_path }
}

# Isolated-ish lab network, 192.168.56.0/24. mode=nat for the build; switch to
# "none" (fully isolated) after provisioning — see README.
resource "libvirt_network" "adlab" {
  name      = "adlab"
  mode      = var.network_mode
  domain    = var.domain
  addresses = ["192.168.56.0/24"]
  dhcp { enabled = false } # static addressing (DC is DNS; we pin IPs)
  dns { enabled = true }
}

# ---------- Linux: base cloud image ----------
resource "libvirt_volume" "ubuntu_base" {
  name   = "ubuntu-jammy-base.qcow2"
  pool   = libvirt_pool.adlab.name
  source = var.ubuntu_cloud_image
  format = "qcow2"
}

locals {
  linux_hosts = {
    "linux-domain"  = { ip = "192.168.56.13", join = true }
    "linux-outside" = { ip = "192.168.56.14", join = false }
  }
}

resource "libvirt_volume" "linux" {
  for_each       = local.linux_hosts
  name           = "adlab-${each.key}.qcow2"
  pool           = libvirt_pool.adlab.name
  base_volume_id = libvirt_volume.ubuntu_base.id
  size           = 21474836480 # 20 GiB
}

resource "libvirt_cloudinit_disk" "linux" {
  for_each = local.linux_hosts
  name     = "adlab-${each.key}-cloudinit.iso"
  pool     = libvirt_pool.adlab.name
  user_data = templatefile("${path.module}/cloud-init/user-data.yaml.tftpl", {
    hostname    = each.key
    do_join     = each.value.join
    domain      = var.domain
    dc_ip       = "192.168.56.10"
    join_script = file("${path.module}/../../scripts/linux/domain-join.sh")
  })
  network_config = templatefile("${path.module}/cloud-init/network.yaml.tftpl", {
    ip = each.value.ip, dc_ip = "192.168.56.10"
  })
}

resource "libvirt_domain" "linux" {
  for_each  = local.linux_hosts
  name      = "adlab-${each.key}"
  memory    = 1024
  vcpu      = 1
  cloudinit = libvirt_cloudinit_disk.linux[each.key].id
  disk { volume_id = libvirt_volume.linux[each.key].id }
  network_interface {
    network_id     = libvirt_network.adlab.id
    addresses      = [each.value.ip]
    wait_for_lease = false
  }
  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }
  graphics {
    type        = "vnc"
    listen_type = "address"
  }
}

# ---------- Windows: from a prepared base qcow2 (see README) ----------
locals {
  windows_hosts = {
    "dc"         = { ip = "192.168.56.10", mem = 4096, vcpu = 2, base = var.windows_server_image }
    "win-member" = { ip = "192.168.56.11", mem = 4096, vcpu = 2, base = var.windows_server_image }
    "win-wks"    = { ip = "192.168.56.12", mem = 4096, vcpu = 2, base = var.windows_client_image }
  }
}

resource "libvirt_volume" "windows_base" {
  for_each = var.windows_server_image != "" ? toset(["server", "client"]) : toset([])
  name     = "windows-${each.key}-base.qcow2"
  pool     = libvirt_pool.adlab.name
  source   = each.key == "server" ? var.windows_server_image : var.windows_client_image
  format   = "qcow2"
}

resource "libvirt_volume" "windows" {
  for_each       = var.windows_server_image != "" ? local.windows_hosts : {}
  name           = "adlab-${each.key}.qcow2"
  pool           = libvirt_pool.adlab.name
  base_volume_id = libvirt_volume.windows_base[each.value.base == var.windows_client_image ? "client" : "server"].id
  size           = 64424509440 # 60 GiB
}

resource "libvirt_domain" "windows" {
  for_each = var.windows_server_image != "" ? local.windows_hosts : {}
  name     = "adlab-${each.key}"
  memory   = each.value.mem
  vcpu     = each.value.vcpu
  disk { volume_id = libvirt_volume.windows[each.key].id }
  network_interface {
    network_id     = libvirt_network.adlab.id
    addresses      = [each.value.ip]
    wait_for_lease = false
  }
  graphics {
    type        = "vnc"
    listen_type = "address"
  }
  # Provisioning is baked into the image firstboot (SetupComplete.cmd running the
  # ../../scripts/ PowerShell). See README "Preparing the Windows images".
}
