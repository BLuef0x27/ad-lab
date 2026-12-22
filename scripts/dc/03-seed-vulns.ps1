#Requires -RunAsAdministrator
<#
  Seed the classic, teachable AD misconfigurations. Idempotent. LAB ONLY — every
  one of these is a deliberate weakness. Covered:
    - Kerberoasting      SPNs on service accounts with weak passwords
    - AS-REP roasting    a user with pre-auth disabled
    - Credentials in AD  a password left in a user 'description'
    - DCSync             replication rights granted to a low-priv account
    - Delegation         unconstrained delegation on a service account
#>
param([string]$Domain = "cyberloop.local")
$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory
for ($i = 0; $i -lt 30; $i++) { try { Get-ADDomain -EA Stop | Out-Null; break } catch { Start-Sleep 5 } }
$netbios = (Get-ADDomain).NetBIOSName

Write-Host "[vuln] Kerberoasting: SPNs on svc_sql / svc_web..."
Set-ADUser svc_sql -ServicePrincipalNames @{Replace = "MSSQLSvc/win-member.${Domain}:1433"} -EA SilentlyContinue
Set-ADUser svc_web -ServicePrincipalNames @{Replace = "HTTP/win-member.$Domain"}          -EA SilentlyContinue

Write-Host "[vuln] AS-REP roasting: disable pre-auth on 'dave'..."
Set-ADAccountControl -Identity dave -DoesNotRequirePreAuth $true -EA SilentlyContinue

Write-Host "[vuln] Credential in a user description on 'carol'..."
Set-ADUser carol -Description "Temp account — password is Summer2026!" -EA SilentlyContinue

Write-Host "[vuln] Unconstrained delegation on svc_web..."
Set-ADAccountControl -Identity svc_web -TrustedForDelegation $true -EA SilentlyContinue

Write-Host "[vuln] DCSync: grant svc_backup replication rights on the domain..."
$base = (Get-ADDomain).DistinguishedName
# DS-Replication-Get-Changes {1131f6aa-...} and ...-All {1131f6ad-...}
& dsacls.exe $base /G "$netbios\svc_backup:CA;Replicating Directory Changes" | Out-Null
& dsacls.exe $base /G "$netbios\svc_backup:CA;Replicating Directory Changes All" | Out-Null

Write-Host "[vuln] GenericAll: give 'helpdesk' full control over the LabAdmins OU..."
& dsacls.exe "OU=LabAdmins,$base" /G "$netbios\helpdesk:GA" /I:T | Out-Null

Write-Host "[vuln] done. See docs/attack-paths.md for the intended chains."
