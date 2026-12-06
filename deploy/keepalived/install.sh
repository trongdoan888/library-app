#!/bin/sh
# Cai Keepalived (host) cho VIP. Doc .env o thu muc goc repo (VM1_IP, VM2_IP, VIP, KEEPALIVED_PASS).
#   sudo ./deploy/keepalived/install.sh vm1|vm2 [iface=ens33]
set -eu
[ "$(id -u)" -eq 0 ] || { echo "can sudo" >&2; exit 1; }
ROLE=${1:?usage: install.sh vm1|vm2 [iface]}; IF=${2:-ens33}
D=$(cd "$(dirname "$0")" && pwd)
# Khong `source` .env: gia tri khac (vd DJANGO_SECRET_KEY) co ky tu dac biet lam vo shell.
env_get() { sed -n "s/^$1=//p" "$D/../../.env" | tail -n1; }
VM1_IP=$(env_get VM1_IP); VM2_IP=$(env_get VM2_IP); VIP=$(env_get VIP); KEEPALIVED_PASS=$(env_get KEEPALIVED_PASS)
: "${VIP:?dat VIP trong .env}"; : "${KEEPALIVED_PASS:?dat KEEPALIVED_PASS trong .env}"
case $ROLE in
  vm1) RID=VM1; ST=MASTER; PRIO=101; SRC=$VM1_IP; PEER=$VM2_IP ;;
  vm2) RID=VM2; ST=BACKUP; PRIO=100; SRC=$VM2_IP; PEER=$VM1_IP ;;
  *) echo "role phai la vm1|vm2" >&2; exit 2 ;;
esac
apt-get install -y keepalived
id keepalived_script >/dev/null 2>&1 || useradd -r -s /usr/sbin/nologin keepalived_script
install -m 755 "$D/check_nginx.sh" /etc/keepalived/check_nginx.sh
sed -e "s|@ROUTER_ID@|$RID|" -e "s|@STATE@|$ST|" -e "s|@IFACE@|$IF|" -e "s|@PRIORITY@|$PRIO|" \
    -e "s|@SRC_IP@|$SRC|" -e "s|@PEER_IP@|$PEER|" -e "s|@PASS@|$KEEPALIVED_PASS|" -e "s|@VIP@|$VIP|" \
    "$D/keepalived.conf.tpl" > /etc/keepalived/keepalived.conf
chmod 600 /etc/keepalived/keepalived.conf
# VRRP = giao thuc IP 112, khong phai TCP/UDP.
iptables -C INPUT -p vrrp -s "$PEER" -j ACCEPT 2>/dev/null || iptables -I INPUT -p vrrp -s "$PEER" -j ACCEPT
command -v netfilter-persistent >/dev/null && netfilter-persistent save || true
systemctl enable --now keepalived
systemctl restart keepalived
ip -br a show "$IF"
