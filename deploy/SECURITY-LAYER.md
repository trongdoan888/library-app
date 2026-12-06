# Lớp bảo mật: ModSecurity (WAF), Suricata IDS + fail2ban, Keepalived

Mô hình: **Suricata chạy IDS** (chỉ phát hiện, ghi `eve.json`), **fail2ban** trên host đọc alert
của luật tự viết (sid 100xxxx trong `deploy/suricata/rules/local.rules`) rồi ban IP bằng iptables.
**ModSecurity + OWASP CRS** trong nginx chặn tấn công web ở HTTPS. **Keepalived** giữ VIP.
nginx, Suricata chạy trong Docker; fail2ban và Keepalived cài trên host.

| | VM1 (.136) | VM2 (.140) |
|---|---|---|
| nginx + ModSecurity | container | container (proxy về VM1 qua `extra_hosts`) |
| Suricata IDS | container | container |
| fail2ban | host | host |
| Keepalived | host, MASTER 101 | host, BACKUP 100 |

Ghi chú:
- nginx dùng image `owasp/modsecurity-crs:nginx-alpine`; `nginx.conf` mount làm template của image.
- ban ở cả `INPUT` và `DOCKER-USER` (cổng publish của Docker không đi qua `INPUT`).
- `ignoreip` trong `jail.local.tpl` có LAN `192.168.111.0/24`: xoá dòng đó khi muốn thử ban thật từ máy trong LAN.
- Suricata nghe cổng 80 (chỉ redirect sang HTTPS); nội dung HTTPS do ModSecurity xử lý.

## 1. VM1

```bash
cd ~/library-app && git pull
# .env: các biến mới ở cuối .env.example; không đặt SURICATA_ARGS (IDS)
sh deploy/nginx/gen-cert.sh 192.168.111.200 192.168.111.136 192.168.111.140   # SAN có VIP
docker compose up -d --remove-orphans
sudo ./deploy/nginx/lock-app-ports.sh 192.168.111.140      # chỉ VM2 vào 3000/8000
sudo ./deploy/suricata/ips-iptables.sh off                  # gỡ NFQUEUE (IPS cũ)
sudo ./deploy/fail2ban/install.sh
```

Kiểm tra:
```bash
curl -sk -o /dev/null -w "%{http_code}\n" "https://192.168.111.136/?id=1%27%20OR%201%3D1--"   # 200 (DetectionOnly)
docker exec library_nginx tail -n1 /var/log/nginx/modsec_audit.json | python3 -m json.tool | head -30
sudo fail2ban-client status suricata-local
sudo fail2ban-client set suricata-local banip 203.0.113.50 && sudo iptables -S | grep f2b; sudo fail2ban-client set suricata-local unbanip 203.0.113.50
```
Sau 1-2 ngày xử lý false positive, đặt `MODSEC_RULE_ENGINE=On` trong `.env`, `docker compose up -d nginx` → request tấn công phải 403.

## 2. VM2

```bash
cd ~/library-app && git pull            # hoặc để GitOps kéo
# copy deploy/nginx/certs/ từ VM1; .env có SURICATA_IFACE=ens33
docker compose -f docker-compose.pg0.yml up -d
sudo ./deploy/fail2ban/install.sh
```

## 3. Keepalived (cả hai máy)

```bash
sudo ./deploy/keepalived/install.sh vm1      # trên VM1
sudo ./deploy/keepalived/install.sh vm2      # trên VM2
```
Failover: `docker stop library_nginx` trên VM1 → VIP sang VM2; `docker start` → VIP về VM1.
`.env` cần `DJANGO_ALLOWED_HOSTS`/`DJANGO_CSRF_TRUSTED_ORIGINS` gồm IP VM2 và VIP.
