#Requires -RunAsAdministrator
<#
  Seed the domain with OUs, users and groups. Runs after the DC reboot. Idempotent:
  every object is created only if missing, so re-runs are safe. All passwords are
  lab-only and intentionally weak/known.
#>
param([string]$Domain = "cyberloop.local")
$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

# Wait for AD Web Services / the directory to be ready after promotion.
for ($i = 0; $i -lt 60; $i++) {
  try { Get-ADDomain -ErrorAction Stop | Out-Null; break }
  catch { Start-Sleep -Seconds 10 }
}

$base = (Get-ADDomain).DistinguishedName
$pw   = ConvertTo-SecureString "Password123!" -AsPlainText -Force

function Ensure-OU($name) {
  $dn = "OU=$name,$base"
  if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name $name -Path $base -ProtectedFromAccidentalDeletion $false
    Write-Host "[dc] +OU $name"
  }
  return $dn
}
function Ensure-User($sam, $display, $ou, [switch]$Enabled) {
  if (-not (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue)) {
    New-ADUser -SamAccountName $sam -Name $display -DisplayName $display `
      -AccountPassword $pw -Enabled:$true -Path $ou `
      -UserPrincipalName "$sam@$Domain" -PasswordNeverExpires $true
    Write-Host "[dc] +user $sam"
  }
}
function Ensure-Group($name, $ou, $scope="Global") {
  if (-not (Get-ADGroup -Filter "Name -eq '$name'" -ErrorAction SilentlyContinue)) {
    New-ADGroup -Name $name -GroupScope $scope -Path $ou
    Write-Host "[dc] +group $name"
  }
}

$ouUsers   = Ensure-OU "LabUsers"
$ouAdmins  = Ensure-OU "LabAdmins"
$ouService = Ensure-OU "ServiceAccounts"
$ouSrv     = Ensure-OU "LabServers"
$ouWks     = Ensure-OU "LabWorkstations"

# Standard users
Ensure-User "alice"  "Alice Analyst"   $ouUsers
Ensure-User "bob"    "Bob Builder"     $ouUsers
Ensure-User "carol"  "Carol Contractor" $ouUsers
Ensure-User "dave"   "Dave Developer"  $ouUsers
# A helpdesk admin (tier-1) and a domain admin wannabe target
Ensure-User "helpdesk" "Helpdesk Admin" $ouAdmins
# Service accounts (SPNs added by the vuln-seed script)
Ensure-User "svc_sql"  "SQL Service"   $ouService
Ensure-User "svc_web"  "Web Service"   $ouService
Ensure-User "svc_backup" "Backup Service" $ouService

# NB: group SamAccountName must not collide with the 'helpdesk' USER (AD SAMs are
# case-insensitive & domain-unique), so the group is named 'HelpdeskAdmins'.
Ensure-Group "HelpdeskAdmins" $ouAdmins
Ensure-Group "SQLAdmins" $ouService
Add-ADGroupMember -Identity "HelpdeskAdmins" -Members "helpdesk" -ErrorAction SilentlyContinue
Add-ADGroupMember -Identity "SQLAdmins" -Members "svc_sql" -ErrorAction SilentlyContinue

Write-Host "[dc] domain objects seeded. Next: 03-seed-vulns.ps1."
