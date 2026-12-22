# AD Lab — libvirt/KVM backend

Local, $0, and faster than VirtualBox for Windows. Creates the same topology as the
Vagrant backend and reuses the provisioning in [`../../scripts/`](../../scripts/).
Config is schema-valid against **dmacvicar/libvirt 0.8.3** (pinned).

> **Linux VMs are fully provisioned here** (cloud image + cloud-init runs the realm
> join). **Windows VMs are created from a prepared qcow2 base image** — libvirt has no
> Vagrant-style WinRM provisioner, so Windows provisioning is baked into the image's
> firstboot (see below). LAB ONLY — see [../../SECURITY.md](../../SECURITY.md).

## 1. Host setup (one-time)

```bash
sudo apt install -y qemu-kvm libvirt-daemon-system virtinst
sudo usermod -aG libvirt,kvm $USER      # then log out/in (you're not in these groups yet)
sudo systemctl enable --now libvirtd
# the lab storage pool directory
sudo mkdir -p /var/lib/libvirt/images/adlab
```

Install Terraform (HashiCorp apt repo, same as Vagrant's) if you don't have it.

## 2. Linux-only first bring-up (no Windows image needed)

```bash
cp terraform.tfvars.example terraform.tfvars    # leave the windows_*_image lines commented
terraform init
terraform apply        # downloads the Ubuntu cloud image, creates the two Linux VMs
```

`linux-domain` runs `scripts/linux/domain-join.sh` on first boot (it will only
*succeed* once the DC exists; until then it logs the failure to
`/var/log/adlab-join.log` and you re-run it).

## 3. Add the Windows hosts

Windows under libvirt needs a **prepared qcow2** with provisioning baked in. Build one
per OS (Server 2022, Win10/11):

1. Create a qcow2 and install Windows unattended from the eval ISO, slipstreaming the
   **virtio** drivers and an `autounattend.xml`. The simplest path is
   [`virt-install`](https://libvirt.org) with the ISO + an autounattend that enables
   WinRM and drops a `SetupComplete.cmd` which runs the matching `../../scripts/` files
   (`dc/01-promote.ps1` + `02` + `03` on the DC image; `member/` and `workstation/` on
   theirs). Convert an existing lab image with `qemu-img convert` if you have one.
2. Point the vars at them and apply:

```hcl
# terraform.tfvars
windows_server_image = "/var/lib/libvirt/images/win2022-adlab.qcow2"
windows_client_image = "/var/lib/libvirt/images/win10-adlab.qcow2"
```

```bash
terraform apply
```

> Baking provisioning into the image is the honest trade for libvirt. If you'd rather
> keep provisioning out of the image, run the `../../scripts/` over WinRM after boot
> with a `null_resource`/`local-exec` calling a WinRM client (e.g. `pywinrm`), the way
> the Vagrant backend does it natively.

## 4. Isolate (recommended once built)

The network is `nat` so package installs work during the build. Once provisioned, set
`network_mode = "none"` in `terraform.tfvars` and `terraform apply` to cut the lab off
from the internet (deliberately-vulnerable hosts should not have egress).

## Teardown

```bash
terraform destroy
```

## Why 0.8.3 (pinned)

The `0.9.x` provider is a ground-up rewrite that maps directly to libvirt domain XML
(very different API). `0.8.3` is the mature, widely-used block-based API this config
targets. Bump deliberately, not automatically.
