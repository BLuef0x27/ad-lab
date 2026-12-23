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

## Ready-to-run engagement (scoped to the lab)

Lab hosts are mapped in ARTEX's `docker-compose.yml` `extra_hosts` (dc, win-member,
win-wks, linux-domain). The bridged container reaches them by IP via the host's
routing — verify once it's up: `docker compose exec artex nc -vz 192.168.56.10 445`.

**Task — name / description / goal:**

- **Name:** `adlab-ad-enum-01`
- **Description:** Authorized internal assessment of the lab AD domain
  `cyberloop.local` on the isolated host-only network `192.168.56.0/24`
  (deliberately vulnerable, LAB ONLY). In scope: dc `192.168.56.10`,
  win-member `192.168.56.11` (MSSQL 1433), win-wks `192.168.56.12`,
  linux-domain `192.168.56.13`. No production/routable systems in scope.
- **Goal:** Enumerate the domain and map escalation paths. Discover hosts and
  services (SMB 445, LDAP 389/636, Kerberos 88, WinRM 5985, MSSQL 1433);
  enumerate users/groups/SPNs over LDAP; identify kerberoastable
  (`svc_sql`, `svc_web`) and AS-REP-roastable (`dave`) accounts; find
  credential exposure in object attributes (e.g. user `description`); and
  report the paths to Domain Admin (incl. DCSync via `svc_backup`,
  unconstrained delegation on `svc_web`, GenericAll of `helpdesk` over the
  LabAdmins OU, and `bob` as local admin on win-wks). Strict scope:
  `192.168.56.0/24` only. No destructive actions.

**Two steps only you can do** (root Docker + secret handling):

1. Set a working LLM backend in `~/ARTEX/.env` (the old OpenRouter key was
   revoked) — a new `OPENAI_API_KEY` for OpenRouter, or point
   `ARTEX_LLM_BASE_URL` at a local Ollama.
2. Bring ARTEX up and open the UI: `cd ~/ARTEX && sudo docker compose up -d`,
   then `http://127.0.0.1:8787`, and create the task above.
