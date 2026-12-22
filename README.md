# AD Lab

**A deliberately-vulnerable Active Directory lab for authorized penetration testing, as code.** One Domain Controller, a member server (+ MSSQL), a Windows workstation, and two Linux boxes (domain-joined + standalone) on an isolated host-only network — built to practice the classic AD attack chains and to throw an autonomous pentester (ARTEX) at.

> **Lab only. Deliberately weak by design.** Known/weak passwords, kerberoastable SPNs, AS-REP roasting, DCSync rights, delegation, creds in AD. **Never attach this to a routable or production network.** See [SECURITY.md](SECURITY.md).

## Topology

| Host | IP | OS | Role |
|---|---|---|---|
| `dc` | 192.168.56.10 | Windows Server 2022 | Domain Controller, DNS (`cyberloop.local`) |
| `win-member` | 192.168.56.11 | Windows Server 2022 | Member server + MSSQL (optional) |
| `win-wks` | 192.168.56.12 | Windows 10/11 | Domain workstation |
| `linux-domain` | 192.168.56.13 | Ubuntu 22.04 | realmd/SSSD domain-joined |
| `linux-outside` | 192.168.56.14 | Ubuntu 22.04 | Standalone — attacker foothold |

All on one VirtualBox host-only network, `192.168.56.0/24`.

## Backends (shared provisioning, swappable creator)

The AD build logic lives in [`scripts/`](scripts/) (PowerShell + shell) and is
backend-agnostic. How the VMs get *created* is pluggable:

- **`Vagrantfile` (VirtualBox)** — the $0 local path, documented below. ✅ built
- **`terraform/`** — a libvirt/KVM variant (local, $0, faster) and an Azure variant
  (cloud, costs money, IaC-portfolio flavor). See [terraform/README.md](terraform/README.md). 🚧 next

## Quick start (Vagrant + VirtualBox)

> **⚠️ Vagrant Cloud box hosting is EOL (Dec 31, 2026).** The `gusztavvargadr/*` Windows
> boxes no longer download without an account, and the registry is being decommissioned.
> **Use the eval-ISO path instead** (proven working): create the VM from a free Microsoft
> [Windows Server eval ISO](https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022),
> install it, set the static IP + enable WinRM, then run `scripts/dc/*.ps1` over WinRM
> (`Administrator`/your lab password). The Linux VMs and the **[libvirt backend](terraform/libvirt/)**
> (Ubuntu cloud image from Canonical) are unaffected. The Vagrant steps below remain for
> reference / self-hosted boxes.


**Prereqs:** VirtualBox (already installed if you ran the SOF-ELK lab) and
[Vagrant](https://developer.hashicorp.com/vagrant/downloads). No Ansible needed —
provisioning is PowerShell/shell over Vagrant's WinRM/SSH.

```bash
vagrant plugin install winrm winrm-fs   # if not already present

# Bring up IN ORDER — the DC must exist before anything can join it.
vagrant up dc                           # ~20–30 min: installs the box, promotes, seeds
vagrant up win-member win-wks linux-domain linux-outside
```

Windows boxes auto-download on first `up` (~10–15 GB total). Budget time and disk
(~40 GB). RDP to any Windows host at `192.168.56.x` (user `Administrator`, the
domain admin password is `vagrant` — inherited from the box at promotion).

## Verify

```bash
vagrant status
# on the DC (vagrant winrm dc -c '...'  or RDP):
#   Get-ADDomain ; Get-ADUser -Filter * | Select SamAccountName
#   Get-ADUser -Filter 'ServicePrincipalName -like "*"' -Properties ServicePrincipalName   # kerberoastable
# from linux-outside, once you have tooling:
#   nxc smb 192.168.56.10            # or: enum4linux-ng, bloodhound-python
```

## Attack it

Intended chains from the seeded misconfigurations are in
[docs/attack-paths.md](docs/attack-paths.md) (kerberoast → svc_sql, AS-REP → dave,
DCSync via svc_backup, creds-in-description → carol, etc.).

## Point ARTEX at it

See [docs/artex-wiring.md](docs/artex-wiring.md) — how the ARTEX Docker container
reaches the `192.168.56.0/24` subnet, and an honest note on what ARTEX can and
can't do against AD out of the box.

## Status & testing note

The provisioning is authored but **not yet machine-verified end to end** (Windows
VMs can't be booted in CI). Expect to bring it up **layer by layer** — get `dc`
green first, then join the rest — and to iterate on the Windows specifics
(box-version quirks, the domain-admin password, DNS/time sync). Known things to
watch are called out inline and in the troubleshooting section below.

## Troubleshooting

- **Member join fails auth:** the forest `Administrator` password equals the box's
  local admin password at promotion time (gusztavvargadr default is `vagrant`). If
  your box differs, update the credential in `scripts/*/01-join.ps1`.
- **Join fails to find the domain:** DNS. Confirm the member's NIC points at
  `192.168.56.10` and `Resolve-DnsName cyberloop.local` works; Kerberos also needs
  rough time sync.
- **VirtualBox host-only range refused:** VirtualBox 7 restricts host-only to
  `192.168.56.0/21` by default — `192.168.56.0/24` is inside it, so no change is
  usually needed; if refused, add it to `/etc/vbox/networks.conf`.
- **MSSQL is slow/flaky:** it's optional — `set ADLAB_SKIP_MSSQL=1`. The
  kerberoastable `MSSQLSvc` SPN exists regardless.

## License

MIT — see [LICENSE](LICENSE). Original work; inspired by the common Vagrant+Ansible
AD-lab pattern, not derived from any unlicensed repo.
