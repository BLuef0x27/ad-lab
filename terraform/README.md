# Terraform backends (planned)

The AD build logic in `../scripts/` is backend-agnostic. These create the VMs and
hand off to the same provisioners.

## `libvirt/` — local KVM ($0, faster than VirtualBox) ✅ built
- Provider: `dmacvicar/libvirt`. Needs `libvirt` + `qemu` installed and your user in
  the `libvirt`/`kvm` groups (`sudo usermod -aG libvirt,kvm $USER`).
- Windows images via a prepared qcow2 (eval ISO + autounattend) or converted boxes.
- Reuses `scripts/` via `remote-exec`/cloud-init. Faster Windows VMs than VirtualBox.

## `azure/` — cloud IaC (costs money) 🚧 next
- Provider: `azurerm`. DC + member + workstation in a private VNet, provisioned with
  the Custom Script Extension running the same PowerShell.
- `apply`/`destroy` fits an ephemeral lab — stand it up for a session, tear it down to
  bound spend. Windows VMs are **not** free-tier. Keep secrets in variables; never commit.

Pick a target and it gets built next; `libvirt` is the natural $0 companion to the
VirtualBox path (and lines up with the KVM/GPU direction).
