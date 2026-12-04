# Kiến trúc hệ thống – Suricata trong dự án Library App

Nguồn: `docker-compose.yml`, `deploy/nginx/nginx.conf`, `deploy/suricata/*`, `deploy/filebeat/filebeat.yml`, `deploy/logstash/logstash.conf`, `deploy/LOGGING.md` (nhánh `feat/suricata-ips`).

## 1. Kết luận kiểm tra: Suricata đã được tích hợp chưa?

**Đã tích hợp ở mức cấu hình trong mã nguồn.** Có service `suricata` trong `docker-compose.yml`, file `suricata.yaml`, file luật `local.rules`, input Filebeat và nhánh xử lý Logstash cho `suricata`.

**Chưa có bằng chứng chạy thực tế trong repo:** không có ảnh chụp, log mẫu, kết quả thử nghiệm hay dashboard Kibana cho Suricata. `deploy/elastic/DASHBOARDS.md` và `demo-attacks.sh` chỉ phục vụ log ứng dụng. Vì vậy tài liệu này mô tả "đã cấu hình", không khẳng định "đã phát hiện thành công".

## 2. Sơ đồ

```mermaid
flowchart LR
  C[Client] -->|HTTP :80| N[Nginx]
  N -->|/ | F[Next.js :3000]
  N -->|/api /admin<br/>X-Request-ID| D[Django :8000]
  D --> P[(PostgreSQL via pgpool)]

  C -. bản sao lưu lượng<br/>af-packet, card ens33 .-> S[Suricata<br/>network_mode: host]

  N -->|stdout JSON| FB[Filebeat]
  D -->|stdout JSON| FB
  S -->|eve.json<br/>volume suricata_logs| FB
  FB -->|beats :5044| L[Logstash]
  L --> E[(Elasticsearch)]
  E --> K[Kibana]
```

## 3. Vai trò từng thành phần

| Thành phần | Vai trò | Trạng thái |
|---|---|---|
| Client | Trình duyệt người dùng hoặc máy tấn công (lab) | – |
| Nginx (:80) | Reverse proxy; ghi access log JSON có `request_id`, `ip`, `uri`; chuyển `X-Request-ID` cho Django | Đã triển khai |
| Django + DRF | API, JWT; log JSON: access, auth, audit/CRUD, có `actor`, `request_id` | Đã triển khai |
| Next.js | Frontend, Nginx route `/` | Đã triển khai |
| PostgreSQL + pgpool | CSDL (HA 3 VM); pgaudit cho DDL/role | Đã triển khai |
| **Suricata 7.0** | Network IDS: bắt gói tin trên `ens33` (cờ `-i`), so khớp 6 luật `local.rules`, ghi `eve.json` | **Đã cấu hình** (chưa có kết quả chạy) |
| Filebeat | Đọc Docker log (autodiscover) và `eve.json` (filestream, chỉ giữ `event_type: alert`, gắn `log_source: suricata`, parse vào `suricata.*`) | Đã cấu hình |
| Logstash (:5044) | Gán data stream (`kind`); với Suricata: `kind=suricata`, copy `suricata.src_ip → ip`, `suricata.http.url → uri` | Đã cấu hình |
| Elasticsearch | Lưu log theo data stream `library-logs-<kind>-*`, retention 30 ngày | Đã triển khai |
| Kibana | Data view `library-logs-*`, Discover, Elastic Security detection rules | Đã triển khai (chưa có dashboard Suricata) |

## 4. Hai loại log cần phân biệt

| | Application log | Suricata alert (Network Security Monitoring) |
|---|---|---|
| Nguồn | Nginx, Django (stdout JSON) | `eve.json` trong volume `suricata_logs` |
| Tầng | Ứng dụng (đã giải mã request) | Gói tin / giao thức mạng |
| Cho biết | Ai (`actor`), làm gì, kết quả (`status`, `event.outcome`) | Có mẫu tấn công trong lưu lượng (SID, signature, IP nguồn/đích, URL) |
| Nhận dạng trong Kibana | `app: backend\|nginx`, `event.category` | `log_source: suricata`, field `suricata.*` |
| Khi gói bị drop (IPS) | Không có log | Vẫn có alert, `suricata.alert.action: blocked` |

**Liên kết:** Suricata ↔ Nginx qua `ip` + `uri` + thời gian; Nginx ↔ Django qua `request_id`; Django → người dùng qua `actor`.

## 5. IDS và IPS trong dự án

| | IDS (mặc định) | IPS (tùy chọn) |
|---|---|---|
| Bật bằng | `SURICATA_ARGS` trống → `-i ${SURICATA_IFACE}` | `SURICATA_ARGS=-q 0` |
| Vị trí | Quan sát bản sao lưu lượng (af-packet) | Inline qua NFQUEUE |
| Điều kiện thêm | – | iptables NFQUEUE ở `DOCKER-USER` và `INPUT` cổng 80, `--queue-bypass` |
| Rule `drop` (1000004, 1000005) | Chỉ ghi alert | Chặn thật (client treo đến timeout, không có RST) |
| Trạng thái | Đã cấu hình | Đã mô tả trong `LOGGING.md`; chưa có kết quả chạy |

## 6. Giới hạn của kiến trúc hiện tại (đã xác minh từ cấu hình)

- Chỉ nạp `local.rules` (6 luật tự viết); không có ET Open. **Không có luật phát hiện port scan.**
- `HOME_NET = 192.168.111.0/24`, `HTTP_PORTS = 80`: thiết kế cho HTTP thuần; nếu bật HTTPS thì Suricata không đọc được nội dung.
- Suricata chỉ thấy lưu lượng qua card `ens33` của VM1; lưu lượng container↔container trên bridge Docker không đi qua card này.
- Filebeat loại mọi event Suricata không phải `alert` (flow, dns, stats… không vào ELK).
- Không có TLS giữa các thành phần log (ghi trong `LOGGING.md`).

## 7. Phần đề xuất (chưa triển khai)

- Dashboard Suricata trong Kibana (wireframe ở slide 8).
- Luật port scan, bộ luật ET Open.
- Detection rule Kibana riêng cho alert Suricata.
- Kịch bản kiểm thử và lưu bằng chứng (slide 9).
- TLS termination trước Suricata nếu bật HTTPS.
