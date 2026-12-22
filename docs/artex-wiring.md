# Pointing ARTEX at the AD lab

## Network path
ARTEX runs in the **root Docker** daemon; the AD lab is on the VirtualBox host-only
net `192.168.56.0/24`. The host sits on both (its `vboxnet` is `192.168.56.1`), so
the container reaches the lab **through the host**:

1. Confirm from the host: `ping 192.168.56.10` (the DC).
2. Give the ARTEX container a route to the subnet. Easiest: run ARTEX on the host
   network (`network_mode: host` in its compose) so it shares the host's routes, or
   add a route/`extra_hosts` entry the way `juice:3000` was mapped to the host IP.
3. From inside the container, verify reachability to the AD ports you need:
   `nc -vz 192.168.56.10 445` (SMB), `389` (LDAP), `88` (Kerberos), `5985` (WinRM).

Scope ARTEX **only** to `192.168.56.0/24`.

## Honest expectations
ARTEX (BaaRai fork) is **web/recon-oriented** — Kali + Playwright + the `norma` SDK.
Full AD attack chains (Kerberoasting, DCSync, BloodHound pathing, SMB/LDAP/Kerberos
abuse) are **not** its strength out of the box; the `panda0x123/artex-ymh`
"intranet operations" fork is the one built for internal ops (tunnels, LD_PRELOAD).
So expect stock ARTEX to do **recon and surface enumeration** well and to struggle
with deep AD escalation. Two mitigations:

- Run the AD-specific chains with purpose-built tooling (nxc, impacket, Rubeus,
  BloodHound) and use ARTEX for the recon/orchestration layer, or
- Try the intranet-ops fork for the internal portion.

And remember the CPU-inference tax: long AD chains are many agent turns and will be
slow until the GPU upgrade.
