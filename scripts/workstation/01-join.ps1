#Requires -RunAsAdministrator
<#
  Join the workstation to the domain and (deliberately) add a standard domain user
  to the local Administrators group — a classic lateral-movement foothold. Idempotent;
  Vagrant reboots after.
#>
param([string]$Domain = "cyberloop.local", [string]$DcIp = "192.168.56.10")
$ErrorActionPreference = "Stop"

if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
  Get-DnsClientServerAddress -AddressFamily IPv4 |
    Where-Object { $_.InterfaceAlias -match "Ethernet" } |
    ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses $DcIp }
  for ($i=0; $i -lt 60; $i++){ if (Resolve-DnsName $Domain -EA SilentlyContinue){break}; Start-Sleep 10 }
  $cred = New-Object System.Management.Automation.PSCredential("$Domain\Administrator",
          (ConvertTo-SecureString "vagrant" -AsPlainText -Force))
  Add-Computer -DomainName $Domain -Credential $cred -Force
  Write-Host "[wks] joined $Domain; reboot pending. Re-run provision to add the local-admin foothold."
  exit 0
}

# Deliberate weakness: domain user 'bob' is a local admin on this workstation.
$netbios = (Get-CimInstance Win32_ComputerSystem).Domain.Split('.')[0]
try { Add-LocalGroupMember -Group "Administrators" -Member "$netbios\bob" -EA Stop
      Write-Host "[wks] added $netbios\bob to local Administrators (deliberate foothold)." }
catch { Write-Host "[wks] bob already a local admin or not yet resolvable: $($_.Exception.Message)" }
