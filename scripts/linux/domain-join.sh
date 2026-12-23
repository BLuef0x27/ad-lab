#!/usr/bin/env bash
# Join this Ubuntu box to the AD domain via realmd/SSSD. Idempotent.
set -euo pipefail
DOMAIN="${DOMAIN:-cyberloop.local}"; DC_IP="${DC_IP:-192.168.56.10}"
ADMIN_USER="${ADMIN_USER:-Administrator}"; ADMIN_PW="${ADMIN_PW:-Password123!}"  # eval-ISO path (see README reality-note)
if realm list 2>/dev/null | grep -qi "$DOMAIN"; then echo "[linux] already joined $DOMAIN"; exit 0; fi

echo "[linux] installing realmd/sssd..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y -qq
apt-get install -y -qq realmd sssd sssd-tools adcli samba-common-bin krb5-user packagekit >/dev/null 2>&1 || true

echo "[linux] pointing DNS at the DC ($DC_IP)..."
# netplan on jammy; add the DC as resolver on the private NIC
mkdir -p /etc/systemd/resolved.conf.d
printf '[Resolve]\nDNS=%s\nDomains=%s\n' "$DC_IP" "$DOMAIN" > /etc/systemd/resolved.conf.d/adlab.conf
systemctl restart systemd-resolved || true

echo "[linux] joining $DOMAIN (domain admin: $ADMIN_USER)..."
echo "$ADMIN_PW" | realm join --user="$ADMIN_USER" "$DOMAIN" || {
  echo "[linux] realm join failed — check DNS/time sync (klist/chrony) and retry"; exit 0; }
# allow domain logins + auto-create home dirs
pam-auth-update --enable mkhomedir >/dev/null 2>&1 || true
realm permit --all || true
echo "[linux] joined $DOMAIN."
