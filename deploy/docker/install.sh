#!/bin/sh
# sudo ./deploy/docker/install.sh   (chay tren moi VM co Docker)
set -eu
[ "$(id -u)" -eq 0 ] || { echo "can sudo" >&2; exit 1; }
D=$(cd "$(dirname "$0")" && pwd)
install -m 755 "$D/fix-bridge-ip.sh" /usr/local/sbin/fix-bridge-ip.sh
install -m 644 "$D/fix-bridge-ip.service" "$D/fix-bridge-ip.timer" /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now fix-bridge-ip.timer
systemctl start fix-bridge-ip.service
systemctl status fix-bridge-ip.service --no-pager | tail -3
