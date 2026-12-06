# Nội dung chi tiết từng slide

Ký hiệu: **[Đã cấu hình]** = có trong mã nguồn · **[Đề xuất]** = chưa triển khai · **[Chưa kiểm chứng]** = chưa có bằng chứng chạy.

## Slide 1 – Giới thiệu
- Đề tài: Triển khai hệ thống phát hiện và giám sát xâm nhập mạng bằng Suricata.
- Dự án: Django/DRF + Next.js + PostgreSQL (pgpool) + Nginx, Docker Compose, GitOps, ELK.
- Mục tiêu: phát hiện tấn công web, truy vết, tập trung cảnh báo vào Kibana, chặn tùy chọn (IPS).
- Phạm vi: phân tích cấu hình; chưa có kết quả chạy thực tế trong repo.

## Slide 2 – Tổng quan Suricata
- Suricata: engine Network IDS/IPS mã nguồn mở (OISF).
- IDS: quan sát, chỉ cảnh báo. IPS: inline, `drop` chặn gói.
- Cơ chế: bắt gói → giải mã giao thức → so khớp luật → ghi EVE JSON.
- EVE JSON: mỗi dòng một sự kiện JSON (`event_type`, `src_ip`, `alert.signature`, `http.url`…). Sơ đồ ví dụ là minh họa cấu trúc.

## Slide 3 – Kiến trúc hệ thống
- Luồng ứng dụng: Client → Nginx :80 → Django (/api, /admin) / Next.js (/) → PostgreSQL.
- Luồng giám sát: Suricata (host network, `ens33`) nhận bản sao lưu lượng.
- Luồng log: Nginx/Django stdout + `eve.json` → Filebeat → Logstash → Elasticsearch → Kibana.
- Phân biệt Application log và Suricata alert.

## Slide 4 – Vị trí và phương thức triển khai
- Container `jasonish/suricata:7.0`, `network_mode: host`, cap `NET_ADMIN/NET_RAW/SYS_NICE`. **[Đã cấu hình]**
- Interface qua `SURICATA_IFACE` (mẫu `ens33`), IDS dùng cờ `-i`.
- IPS: `SURICATA_ARGS=-q 0` + iptables NFQUEUE (`DOCKER-USER`, `INPUT`) + `--queue-bypass`. **[Mô tả trong LOGGING.md, chưa có kết quả]**

## Slide 5 – Cấu hình
- `HOME_NET: [192.168.111.0/24]`, `EXTERNAL_NET: !$HOME_NET`, `HTTP_PORTS: 80`.
- `af-packet: interface: ens33`; `rule-files: local.rules`.
- `eve-log: filename eve.json, community-id: true`.
- 6 luật: 1000001 SQLi, 1000002/3 XSS, 1000004 Path Traversal (drop), 1000005 Scanner UA (drop), 1000006 Brute force (≥5 POST /api/token / 10 s / IP).

## Slide 6 – Tình huống tấn công
| Tình huống | Theo cấu hình | Giới hạn |
|---|---|---|
| SQLi | Luật 1000001 | Né bằng encoding; không biết thành công hay không |
| XSS | 1000002, 1000003 | Chỉ chuỗi `<script` |
| Path traversal / Scanner | 1000004, 1000005 | Đổi User-Agent thì né |
| Brute force | 1000006 | Tấn công chậm/phân tán |
| Port scan | **Chưa có luật** | Cần thêm luật/ET Open |
| Truy cập bất thường | Chưa có luật chung; Kibana rule 401/403 | – |

Tất cả **[Chưa kiểm chứng]**.

## Slide 7 – Quy trình xử lý cảnh báo
Network traffic → Suricata → `eve.json` → Filebeat (parse, `log_source: suricata`, chỉ giữ `alert`) → Logstash (`kind=suricata`, `src_ip→ip`, `http.url→uri`) → Elasticsearch (`library-logs-suricata-*`) → Kibana.

## Slide 8 – Kibana
- Dashboard **[Đề xuất]** dạng wireframe; repo chưa có dashboard/ảnh chụp Suricata.
- Panel: cảnh báo theo thời gian, top IP nguồn, theo signature, số alert bị chặn, IP/cổng đích, so sánh với log ứng dụng.
- Phân biệt: `log_source:"suricata"` so với `event.category`.

## Slide 9 – Kiểm thử
7 kịch bản (kết nối, quét cổng, SQLi, XSS/path traversal, scanner/brute force, eve.json, Kibana). Kết quả dự kiến có; **kết quả thực tế: chưa thực hiện**. Dự kiến: quét cổng không alert.

## Slide 10 – Đánh giá
- Ưu: thấy lưu lượng độc lập ứng dụng, luật linh hoạt, EVE JSON, dùng lại pipeline.
- Hạn chế: 6 luật, không port scan, mù HTTPS, rủi ro false positive khi IPS.
- Cải thiện: kiểm thử có bằng chứng, dashboard, luật, TLS.

## Slide 11 – Kết luận
Network IDS/IPS + Application Logging bổ sung nhau (ai/làm gì/kết quả ↔ có mẫu tấn công). Hướng phát triển: kiểm thử, luật, dashboard, IPS có kiểm soát, HTTPS/TLS.

---

## Giải thích thuật ngữ
- **IDS / IPS**: hệ thống phát hiện / ngăn chặn xâm nhập. IPS đặt inline nên có thể chặn.
- **EVE JSON**: định dạng log JSON đầu ra chính của Suricata (`eve.json`).
- **HOME_NET**: dải IP được bảo vệ, dùng trong luật (`$HOME_NET`).
- **af-packet**: cơ chế Linux để Suricata đọc gói tin từ card mạng (IDS).
- **NFQUEUE**: hàng đợi netfilter đưa gói tin cho chương trình userspace (Suricata) quyết định accept/drop (IPS).
- **SID**: Signature ID, mã định danh luật (1000001…).
- **pcre**: regex dùng trong luật. **threshold**: giới hạn/đếm sự kiện trong thời gian.
- **community-id**: hash luồng chuẩn để liên kết sự kiện giữa các công cụ.
- **Filebeat / Logstash**: thu thập log / xử lý và định tuyến log trước khi vào Elasticsearch.
- **Data stream**: dạng index theo thời gian của Elasticsearch (`library-logs-suricata-*`).
- **KQL**: ngôn ngữ truy vấn của Kibana.
- **request_id**: mã Nginx sinh, gửi sang Django bằng header `X-Request-ID` để nối log.
- **Network Security Monitoring vs Application Logging**: giám sát lưu lượng/gói tin vs ghi lại hành vi bên trong ứng dụng.
