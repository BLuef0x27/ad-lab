# Security / safe-use

This repository builds an **intentionally vulnerable** Active Directory environment
for **authorized** security practice on hardware you own.

- **Isolated by construction.** Everything sits on a VirtualBox **host-only**
  network (`192.168.56.0/24`) with no route to the internet or any other network.
- **Deliberately weak.** Known passwords, kerberoastable SPNs, AS-REP roasting,
  DCSync rights, unconstrained delegation, and credentials stored in AD are *the
  point*. Treat every host as compromised.
- **Never expose it.** Do not bridge these VMs to a LAN, VPN, cloud, or any
  routable network. Do not reuse its passwords or domain anywhere real.
- **Attack only this lab.** The included tooling and any autonomous agents (ARTEX,
  CAI, etc.) must be pointed only at `192.168.56.0/24`. Offensive activity against
  anything you do not own is out of scope and not supported.
- **Tear down with `vagrant destroy -f`** when finished.
