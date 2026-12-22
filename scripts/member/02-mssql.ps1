#Requires -RunAsAdministrator
<#
  OPTIONAL and the heaviest layer. Installs SQL Server Express (eval) and creates a
  lab database the kerberoastable svc_sql account owns. Best-effort and NON-FATAL:
  a failure here does not brick the member server. SQL's silent installer is large
  and finicky, so this is kept simple and skippable — set ADLAB_SKIP_MSSQL=1 to skip.
#>
param([string]$Domain = "cyberloop.local")
$ErrorActionPreference = "Continue"

if ($env:ADLAB_SKIP_MSSQL -eq "1") { Write-Host "[mssql] skipped (ADLAB_SKIP_MSSQL=1)."; exit 0 }
if (Get-Service -Name "MSSQL*" -EA SilentlyContinue) { Write-Host "[mssql] already installed."; exit 0 }

try {
  if (-not (Get-Command choco -EA SilentlyContinue)) {
    Write-Host "[mssql] installing chocolatey..."
    Set-ExecutionPolicy Bypass -Scope Process -Force
    [System.Net.ServicePointManager]::SecurityProtocol = 3072
    iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
  }
  Write-Host "[mssql] installing SQL Server Express (this is slow)..."
  & choco install sql-server-express -y --no-progress
  Write-Host "[mssql] installed. Create the lab DB manually or extend this script:"
  Write-Host "        sqlcmd -Q \"CREATE DATABASE LabDB;\"  and map svc_sql as needed."
} catch {
  Write-Warning "[mssql] install failed (non-fatal): $($_.Exception.Message)"
  Write-Warning "[mssql] the kerberoastable MSSQLSvc SPN on svc_sql still exists for roasting practice."
}
