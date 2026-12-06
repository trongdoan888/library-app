#!/bin/sh
# nginx chay trong Docker: khi container song, docker-proxy lang nghe 443 tren host.
# Chi kiem tra nginx - Suricata/Filebeat/ELK/backend loi KHONG duoc chuyen VIP.
ss -ltn 'sport = :443' | grep -q LISTEN
