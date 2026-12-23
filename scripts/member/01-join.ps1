#Requires -RunAsAdministrator
<#
  Join this Windows server to the domain. Points DNS at the DC first (a domain
  join fails without it). Idempotent: exits if already joined. Vagrant reboots
  after (reboot: true).
#>
param(
  [string]$Domain = "cyberloop.local",
  [string]$DcIp = "192.168.56.10",
  [string]$JoinUser = "Administrator",
  [string]$JoinPassword = "Password123!",  # eval-ISO path: forest admin pw set at promotion (see README reality-note)
  [string]$NewName = "win-member"          # rename on join so the svc_web/svc_sql SPNs (HTTP|MSSQLSvc/win-member) resolve to a real host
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
  "$Domain\$JoinUser",
  (ConvertTo-SecureString $JoinPassword -AsPlainText -Force))
# The forest's Administrator password is the local admin pw inherited at promotion.
if ($NewName -and $NewName -ne $env:COMPUTERNAME) {
  Write-Host "[join] joining $Domain and renaming to $NewName..."
  Add-Computer -DomainName $Domain -Credential $cred -NewName $NewName -Force
} else {
  Add-Computer -DomainName $Domain -Credential $cred -Force
}
Write-Host "[join] joined; Vagrant will reboot."
