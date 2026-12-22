# AD Lab — a deliberately-vulnerable Active Directory lab for authorized pentesting.
#
# Topology (one /24 host-only network, 192.168.56.0/24):
#   dc              192.168.56.10   Windows Server 2022  — Domain Controller, DNS
#   win-member      192.168.56.11   Windows Server 2022  — member server + MSSQL
#   win-wks         192.168.56.12   Windows 10/11        — domain workstation
#   linux-domain    192.168.56.13   Ubuntu 22.04         — realmd/SSSD domain-joined
#   linux-outside   192.168.56.14   Ubuntu 22.04         — standalone (attacker foothold)
#
# Provisioning is PowerShell/shell over Vagrant's WinRM/SSH — no Ansible controller.
# Bring up IN ORDER (members need the DC's DNS/domain first): see README.md.
#
#   vagrant up dc
#   vagrant up win-member win-wks linux-domain linux-outside
#
# LAB ONLY. Deliberately weak. Never expose to a routable/production network. See SECURITY.md.

DOMAIN      = "cyberloop.local"
NETBIOS     = "CYBERLOOP"
DC_IP       = "192.168.56.10"
SAFE_MODE_PW = "SafeMode#2026!"   # DSRM password (lab only)

# Windows boxes: gusztavvargadr/* are actively maintained, VirtualBox-ready evals.
WIN_SERVER_BOX = "gusztavvargadr/windows-server"      # 2022 Standard
WIN_CLIENT_BOX = "gusztavvargadr/windows-10"          # swap to windows-11 if preferred
LINUX_BOX      = "bento/ubuntu-22.04"

Vagrant.configure("2") do |config|
  config.vm.boot_timeout = 1800
  config.winrm.retry_limit = 60
  config.winrm.retry_delay = 10

  # ---- Domain Controller --------------------------------------------------
  config.vm.define "dc" do |dc|
    dc.vm.box = WIN_SERVER_BOX
    dc.vm.hostname = "dc"
    dc.vm.communicator = "winrm"
    dc.vm.network "private_network", ip: DC_IP
    dc.vm.provider "virtualbox" do |v|
      v.name = "adlab-dc"; v.memory = 4096; v.cpus = 2
    end
    # 1) promote to DC (installs AD-DS + DNS, creates the forest, then reboots)
    dc.vm.provision "shell", path: "scripts/dc/01-promote.ps1",
      args: ["-Domain", DOMAIN, "-NetBIOS", NETBIOS, "-SafeModePassword", SAFE_MODE_PW],
      reboot: true
    # 2) after the reboot, seed OUs / users / groups and the deliberate misconfigs
    dc.vm.provision "shell", path: "scripts/dc/02-domain-objects.ps1", args: ["-Domain", DOMAIN]
    dc.vm.provision "shell", path: "scripts/dc/03-seed-vulns.ps1", args: ["-Domain", DOMAIN]
  end

  # ---- Member server (+ MSSQL) -------------------------------------------
  config.vm.define "win-member" do |m|
    m.vm.box = WIN_SERVER_BOX
    m.vm.hostname = "win-member"
    m.vm.communicator = "winrm"
    m.vm.network "private_network", ip: "192.168.56.11"
    m.vm.provider "virtualbox" do |v|
      v.name = "adlab-win-member"; v.memory = 4096; v.cpus = 2
    end
    m.vm.provision "shell", path: "scripts/member/01-join.ps1",
      args: ["-Domain", DOMAIN, "-DcIp", DC_IP], reboot: true
    m.vm.provision "shell", path: "scripts/member/02-mssql.ps1", args: ["-Domain", DOMAIN]
  end

  # ---- Domain workstation -------------------------------------------------
  config.vm.define "win-wks" do |w|
    w.vm.box = WIN_CLIENT_BOX
    w.vm.hostname = "win-wks"
    w.vm.communicator = "winrm"
    w.vm.network "private_network", ip: "192.168.56.12"
    w.vm.provider "virtualbox" do |v|
      v.name = "adlab-win-wks"; v.memory = 4096; v.cpus = 2
    end
    w.vm.provision "shell", path: "scripts/workstation/01-join.ps1",
      args: ["-Domain", DOMAIN, "-DcIp", DC_IP], reboot: true
  end

  # ---- Linux, domain-joined ----------------------------------------------
  config.vm.define "linux-domain" do |l|
    l.vm.box = LINUX_BOX
    l.vm.hostname = "linux-domain"
    l.vm.network "private_network", ip: "192.168.56.13"
    l.vm.provider "virtualbox" do |v|
      v.name = "adlab-linux-domain"; v.memory = 1024; v.cpus = 1
    end
    l.vm.provision "shell", path: "scripts/linux/domain-join.sh",
      env: {"DOMAIN" => DOMAIN, "DC_IP" => DC_IP}
  end

  # ---- Linux, standalone (attacker foothold) ------------------------------
  config.vm.define "linux-outside" do |l|
    l.vm.box = LINUX_BOX
    l.vm.hostname = "linux-outside"
    l.vm.network "private_network", ip: "192.168.56.14"
    l.vm.provider "virtualbox" do |v|
      v.name = "adlab-linux-outside"; v.memory = 1024; v.cpus = 1
    end
  end
end
