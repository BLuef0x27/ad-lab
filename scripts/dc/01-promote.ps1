#Requires -RunAsAdministrator
<#
  Promote this server to a Domain Controller (new forest). Idempotent: if the box
  is already a DC, it exits cleanly so re-provisioning is safe. Vagrant reboots
  the VM after this script (reboot: true), which the promotion needs.
#>
param(
  [string]$Domain = "cyberloop.local",
  [string]$NetBIOS = "CYBERLOOP",
  [string]$SafeModePassword = "SafeMode#2026!"
)
$ErrorActionPreference = "Stop"

# Already a DC? (DomainRole 4 = backup DC, 5 = primary DC) -> nothing to do.
$role = (Get-CimInstance Win32_ComputerSystem).DomainRole
if ($role -ge 4) {
  Write-Host "[dc] already a domain controller (role=$role) — skipping promotion."
  exit 0
}

Write-Host "[dc] pointing DNS client at itself and installing AD-DS + DNS roles..."
# The DC resolves the domain via its own DNS; point the primary NIC at loopback.
Get-DnsClientServerAddress -AddressFamily IPv4 |
  Where-Object { $_.InterfaceAlias -notmatch "Loopback" } |
  ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses "127.0.0.1" -ErrorAction SilentlyContinue }

Install-WindowsFeature -Name AD-Domain-Services, DNS -IncludeManagementTools | Out-Null

Write-Host "[dc] promoting to a new forest: $Domain ($NetBIOS)..."
Import-Module ADDSDeployment
$secure = ConvertTo-SecureString $SafeModePassword -AsPlainText -Force
Install-ADDSForest `
  -DomainName $Domain `
  -DomainNetbiosName $NetBIOS `
  -SafeModeAdministratorPassword $secure `
  -InstallDns `
  -DomainMode "WinThreshold" `
  -ForestMode "WinThreshold" `
  -NoRebootOnCompletion:$true `
  -Force

Write-Host "[dc] promotion configured; Vagrant will reboot. Next: 02-domain-objects.ps1."
