#!/bin/sh
# Self-signed cert cho HTTPS. Dung: ./gen-cert.sh 192.168.111.136   (IP hoac domain)
set -e
H=${1:?usage: gen-cert.sh <ip-or-domain>}
cd "$(dirname "$0")"; mkdir -p certs
case $H in *[!0-9.]*) SAN="DNS:$H";; *) SAN="IP:$H";; esac
openssl req -x509 -nodes -newkey rsa:2048 -days 825 -keyout certs/tls.key -out certs/tls.crt \
  -subj "/CN=$H" -addext "subjectAltName=$SAN"
