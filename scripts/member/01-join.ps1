#Requires -RunAsAdministrator
<#
  Join this Windows server to the domain. Points DNS at the DC first (a domain
  join fails without it). Idempotent: exits if already joined. Vagrant reboots
  after (reboot: true).
#>
param(
  [string]$Domain = "cyberloop.local",
  [string]$DcIp = "192.168.56.10"
)
$ErrorActionPreference = "Stop"

if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
  Write-Host "[join] already domain-joined — skipping."
  exit 0
}

Write-Host "[join] pointing DNS at the DC ($DcIp)..."
Get-DnsClientServerAddress -AddressFamily IPv4 |
  Where-Object { $_.InterfaceAlias -match "Ethernet" } |
  ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses $DcIp }

# Wait until the domain resolves before attempting the join.
for ($i = 0; $i -lt 60; $i++) {
  if (Resolve-DnsName $Domain -EA SilentlyContinue) { break }
  Start-Sleep 10
}

Write-Host "[join] joining $Domain..."
$cred = New-Object System.Management.Automation.PSCredential(
  "$Domain\Administrator",
  (ConvertTo-SecureString "vagrant" -AsPlainText -Force))   # default gusztavvargadr admin pw; DC's built-in admin
# Note: the forest's Administrator password is the local admin pw inherited at promotion.
Add-Computer -DomainName $Domain -Credential $cred -Force
Write-Host "[join] joined; Vagrant will reboot."
