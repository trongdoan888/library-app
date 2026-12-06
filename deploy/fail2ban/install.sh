#!/bin/sh
# Cai fail2ban tren HOST (VM1 va VM2): ban IP khi Suricata IDS bao alert tu luat local.
#   sudo ./deploy/fail2ban/install.sh
# Suricata chay trong Docker, eve.json nam trong volume suricata_logs.
set -eu
[ "$(id -u)" -eq 0 ] || { echo "can sudo" >&2; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
EVE="$(docker volume inspect library-app_suricata_logs -f '{{.Mountpoint}}')/eve.json"
[ -e "$EVE" ] || { echo "khong thay $EVE (suricata da chay chua?)" >&2; exit 1; }
apt-get install -y fail2ban
install -m 644 "$D/suricata-local.conf" /etc/fail2ban/filter.d/suricata-local.conf
sed "s|@EVE@|$EVE|" "$D/jail.local.tpl" > /etc/fail2ban/jail.local
fail2ban-client -t
systemctl enable --now fail2ban
systemctl restart fail2ban
sleep 2
fail2ban-client status suricata-local
