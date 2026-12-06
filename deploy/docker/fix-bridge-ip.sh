#!/bin/sh
# Gan lai IPv4 gateway cho cac cau Docker (br-<id>) neu mat.
# Nguyen nhan: systemd-networkd restart (apt/needrestart, netplan apply) xoa dia chi tren
# cau Docker; Docker khong gan lai -> host khong toi duoc container, cong publish treo,
# pgpool/backend mat ket noi. Chay boi fix-bridge-ip.timer (moi 30s va luc boot).
set -eu
for id in $(docker network ls -q --filter driver=bridge); do
  [ "$(docker network inspect "$id" -f '{{.Name}}')" = bridge ] && continue   # docker0 do Docker tu quan ly
  br=$(docker network inspect "$id" -f '{{index .Options "com.docker.network.bridge.name"}}')
  [ -n "$br" ] || br="br-$(echo "$id" | cut -c1-12)"
  set -- $(docker network inspect "$id" -f '{{range .IPAM.Config}}{{.Gateway}} {{.Subnet}} {{end}}')
  gw=${1:-}; subnet=${2:-}
  [ -n "$gw" ] && [ -n "$subnet" ] || continue
  ip link show dev "$br" >/dev/null 2>&1 || continue
  ip -4 addr show dev "$br" | grep -q "inet $gw/" && continue
  ip addr add "$gw/${subnet#*/}" dev "$br" && echo "restored $gw on $br"
done
