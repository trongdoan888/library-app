#!/bin/sh
# VM1: cong 3000/8000 publish tren IP LAN de nginx cua VM2 proxy ve. Docker bo qua
# INPUT nen chan o DOCKER-USER: chi VM2 duoc vao tu card mang that (traffic noi bo
# giua container khong di qua -i <iface> nen khong bi anh huong).
#   sudo ./deploy/nginx/lock-app-ports.sh <VM2_IP> [iface=ens33]
# Chay lai nhieu lan van an toan. Giu qua reboot: netfilter-persistent save.
set -eu
[ "$(id -u)" -eq 0 ] || { echo "can sudo" >&2; exit 1; }
VM2=${1:?usage: lock-app-ports.sh <VM2_IP> [iface]}; IF=${2:-ens33}
R="-i $IF -p tcp -m multiport --dports 3000,8000"
iptables -C DOCKER-USER $R -j DROP 2>/dev/null || iptables -I DOCKER-USER $R -j DROP
iptables -C DOCKER-USER $R -s "$VM2" -j ACCEPT 2>/dev/null || iptables -I DOCKER-USER $R -s "$VM2" -j ACCEPT
iptables -S DOCKER-USER
