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

## Run notes from the first engagement (task 14, 2026-12-23)

**Result:** ARTEX did full service recon, a 262-object LDAP dump, and AS-REP-roasted
`dave` end-to-end (unauth AS-REP -> hashcat -> TGT -> authenticated LDAP) — verified
true against the DC. It also captured `carol`'s cleartext `description` cred in its
dump. It then ended on **budget exhaustion** (a clean wrap-up, shown as "timed out"),
leaving the other seeded paths unexamined.

### Known limitation: ARTEX misses ACL-based escalation
ARTEX's hand-rolled LDAP dump requested `nTSecurityDescriptor` **without the
`LDAP_SERVER_SD_FLAGS` control**, so as a non-privileged user the DC returned an
**empty** SD for every object (`"nTSecurityDescriptor": []`). It therefore captured
**zero ACEs** and cannot see the **DCSync** (`svc_backup`) or **GenericAll**
(`helpdesk` -> LabAdmins OU) edges — both confirmed present on the DC. More budget
won't fix this; it's a tooling gap.

**Follow-up for the ACL layer — use BloodHound** (it sets the SD-flags control
correctly):
```
bloodhound-python -c DCOnly -u dave -p 'Password123!' -d cyberloop.local -ns 192.168.56.10
# or SharpHound from a domain host; then import the zip into BloodHound to see the
# DCSync and GenericAll paths to Domain Admin.
```
Split of labor: ARTEX for recon / roasting / attribute-creds; BloodHound (+ nxc /
impacket / Rubeus) for ACL edges and the deep AD chain.

### Completing the run instead of timing out
The timeout was the explicit `ARTEX_TASK_BUDGET_TURNS=120` cap, not rate-limiting
(the model, deepseek-v4.1-flash, threw only a few transient 503/504s). Options:

1. **Revive the finished task** — a revive/restart starts a *fresh* budget and
   continues from the saved ledger (no re-doing recon). Quickest way to pick up the
   remaining paths.
2. **Raise the budget** in `.env`, then `docker compose up -d` to reload:
   `ARTEX_TASK_BUDGET_TURNS=400`, `ARTEX_INTENT_BUDGET_TURNS=50`. Recon + the whole
   dump ate most of 120; ~300-400 gives room for the rest.
3. **Split into focused tasks** — one path per task (e.g. "kerberoast the service
   accounts", "confirm carol's description cred + bob local-admin"); each gets its
   own fresh 120-turn budget and yields a cleaner per-finding report.
4. **Don't make ARTEX burn turns on the ACL paths** — scope DCSync/GenericAll out of
   its goal and run those with BloodHound (above), since its LDAP can't see them.

Cost/time note: more turns = more model calls = slower on CPU inference until the
GPU upgrade; prefer (1)/(3) over a very large single budget.
