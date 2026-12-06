# Lớp bảo mật: ModSecurity, CrowdSec, Suricata, Keepalived

Triển khai theo "Hướng dẫn cài đặt hệ thống giám sát Suricata, ModSecurity, Keepalived",
nhưng chạy trong Docker (cùng cách repo đang làm) thay vì cài lên host.
Khác hướng dẫn gốc: nginx+ModSecurity là image `owasp/modsecurity-crs:nginx-alpine`
(không biên dịch module); Suricata VM1 đã có sẵn (xem LOGGING.md), VM2 thêm mới;
CrowdSec engine là container, chỉ bouncer cài trên host; log file cho CrowdSec dùng
định dạng `combined` (parser nginx của CrowdSec không đọc được format `$remote_port` ở mục 2.4).

| | VM1 (.136) | VM2 (.140) |
|---|---|---|
| nginx + ModSecurity | container | container (proxy về VM1 qua `extra_hosts`) |
| Suricata IPS | container (có sẵn) | container (mới) |
| CrowdSec | engine + bouncer host | không |
| Keepalived | host, MASTER 101 | host, BACKUP 100 |

## 1. VM1

```bash
cd ~/library-app && git pull
# .env: thêm các biến mới ở cuối .env.example (CROWDSEC_BOUNCER_KEY: openssl rand -hex 32)
sh deploy/nginx/gen-cert.sh 192.168.111.200 192.168.111.136 192.168.111.140   # SAN có VIP
docker compose up -d
sudo ./deploy/nginx/lock-app-ports.sh 192.168.111.140      # chỉ VM2 vào 3000/8000
sudo CROWDSEC_BOUNCER_KEY=<giá trị trong .env> ./deploy/crowdsec/install-bouncer.sh
sudo ./deploy/suricata/ips-iptables.sh on && sudo netfilter-persistent save
```

Kiểm tra:
```bash
curl -sk -o /dev/null -w "%{http_code}\n" "https://192.168.111.136/?id=1%27%20OR%201%3D1--"   # 200/302 (DetectionOnly)
docker exec library_nginx tail -n1 /var/log/nginx/modsec_audit.json | python3 -m json.tool | head -30
docker exec library_crowdsec cscli metrics         # acquisition đọc được access.log
docker exec library_crowdsec cscli bouncers list   # bouncer "firewall" Valid
```
Sau 1-2 ngày xử lý false positive (rule nào chặn nhầm: tìm id trong `modsec_audit.json`), đặt
`MODSEC_RULE_ENGINE=On` trong `.env`, `docker compose up -d nginx`, thử lại → phải 403.
Suricata: `curl -m 5 "http://192.168.111.136/?x=1%20UNION%20SELECT"` treo, có alert trong eve.json.
Chặn CrowdSec thử: `docker exec library_crowdsec cscli decisions add --ip 203.0.113.50 --duration 5m` (LAN đã whitelist).

## 2. VM2 (chỉ sau khi VM1 ổn)

```bash
cd ~/library-app && git pull
# copy deploy/nginx/certs/ và .env từ VM1 (cùng cert, SAN có VIP)
docker compose -f docker-compose.pg0.yml up -d
sudo ./deploy/suricata/ips-iptables.sh on && sudo netfilter-persistent save
```
Thử độc lập: lặp lại các `curl` trên với `https://192.168.111.140`.
Lưu ý `.env` cần `SURICATA_IFACE`/`SURICATA_ARGS` đúng card mạng VM2, và theo dõi CPU/RAM của pg-0.

## 3. Keepalived (cả hai máy)

```bash
sudo ./deploy/keepalived/install.sh vm1      # trên VM1
sudo ./deploy/keepalived/install.sh vm2      # trên VM2
ip -br a show ens33                          # VM1 thấy 192.168.111.200/24
```
Failover: `docker stop library_nginx` trên VM1 → ~4-6 s sau VIP sang VM2
(`ip -br a` trên VM2; `curl -sk https://192.168.111.200/` vẫn trả trang). `docker start library_nginx` → VIP về VM1.

## Chưa kiểm chứng

Chưa chạy được trên VM thật: tên biến `MODSEC_*` và đường dẫn `/etc/modsecurity.d/setup.conf`
là theo image OWASP CRS chính thức, kiểm bằng `docker logs library_nginx` và `docker exec library_nginx nginx -t`
ngay lần `up` đầu. Thời gian failover là ước tính, cần đo.
