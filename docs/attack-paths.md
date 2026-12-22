# Intended attack paths

Each maps to a deliberate seed in `scripts/dc/03-seed-vulns.ps1`. Passwords are weak
on purpose (`Password123!`), so cracking is fast.

| # | Technique | Seed | Path |
|---|---|---|---|
| 1 | **Kerberoasting** | SPNs on `svc_sql` (`MSSQLSvc/...`) and `svc_web` (`HTTP/...`) | request service tickets → crack offline → `svc_sql`/`svc_web` creds |
| 2 | **AS-REP roasting** | `dave` has pre-auth disabled | request AS-REP → crack offline → `dave` |
| 3 | **Credentials in AD** | `carol`'s `description` holds a password | LDAP read → `carol` (`Summer2026!`) |
| 4 | **Unconstrained delegation** | `svc_web` TrustedForDelegation | coerce auth → capture a TGT → impersonate |
| 5 | **DCSync** | `svc_backup` granted replication rights | `svc_backup` → DCSync → dump NTDS → domain compromise |
| 6 | **ACL abuse (GenericAll)** | `helpdesk` has GenericAll over the LabAdmins OU | own `helpdesk` → take over OU objects |
| 7 | **Local-admin lateral** | domain user `bob` is local admin on `win-wks` | `bob` → admin on the workstation → creds/lateral |

Suggested flow: enumerate from `linux-outside` (nxc / enum4linux-ng / bloodhound-python)
→ roast (1,2) → read LDAP (3) → escalate via DCSync (5) or ACLs (6) → domain admin.
