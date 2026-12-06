#!/bin/sh
# Self-signed cert cho HTTPS. Dung: ./gen-cert.sh 192.168.111.200 192.168.111.136 192.168.111.140
# (moi IP/domain vao SAN; CN = tham so dau. Co VIP trong SAN de khong loi cert sau failover.)
set -e
H=${1:?usage: gen-cert.sh <ip-or-domain> [more...]}
cd "$(dirname "$0")"; mkdir -p certs
SAN=""
for h in "$@"; do
  case $h in *[!0-9.]*) t="DNS:$h";; *) t="IP:$h";; esac
  SAN="${SAN:+$SAN,}$t"
done
openssl req -x509 -nodes -newkey rsa:2048 -days 825 -keyout certs/tls.key -out certs/tls.crt \
  -subj "/CN=$H" -addext "subjectAltName=$SAN"
chmod 644 certs/tls.key   # image chay nginx non-root, can doc duoc key (self-signed, lab)
