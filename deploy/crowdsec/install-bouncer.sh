#!/bin/sh
# Cai firewall bouncer (iptables) tren HOST VM1. Engine chay trong docker (service crowdsec).
#   sudo CROWDSEC_BOUNCER_KEY=<cung gia tri trong .env> ./deploy/crowdsec/install-bouncer.sh
# Chain DOCKER-USER bat buoc: cong 80/443 la cong publish cua Docker, goi di qua
# FORWARD/DOCKER-USER chu khong qua INPUT.
set -eu
[ "$(id -u)" -eq 0 ] || { echo "can sudo" >&2; exit 1; }
: "${CROWDSEC_BOUNCER_KEY:?dat CROWDSEC_BOUNCER_KEY}"
if ! command -v cscli >/dev/null 2>&1 && [ ! -f /etc/apt/sources.list.d/crowdsec_crowdsec.list ]; then
  curl -s https://install.crowdsec.net | sh
fi
apt-get install -y crowdsec-firewall-bouncer-iptables
cat > /etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml <<CONF
mode: iptables
update_frequency: 10s
log_mode: file
log_dir: /var/log/
log_level: info
api_url: http://127.0.0.1:8080/
api_key: ${CROWDSEC_BOUNCER_KEY}
disable_ipv6: true
deny_action: DROP
deny_log: false
supported_decisions_types:
  - ban
blacklists_ipv4: crowdsec-blacklists
ipset_type: nethash
iptables_chains:
  - INPUT
  - DOCKER-USER
CONF
systemctl enable --now crowdsec-firewall-bouncer
systemctl restart crowdsec-firewall-bouncer
docker exec library_crowdsec cscli bouncers list
