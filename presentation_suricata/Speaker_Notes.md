# Speaker Notes – Suricata (≈ 8–12 phút)

> Lời thuyết trình theo từng slide, mỗi slide khoảng 45–60 giây. Phần nào ghi "chưa kiểm chứng" thì giữ nguyên khi nói, đừng nói như đã thử thành công.

## Slide 1 – Triển khai hệ thống phát hiện và giám sát xâm nhập mạng bằng Suricata

Xin chào thầy cô và các bạn. Đề tài của em là triển khai hệ thống phát hiện và giám sát xâm nhập mạng bằng Suricata, áp dụng cho một website quản lý thư viện do em xây dựng. Hệ thống gồm backend Django REST, frontend Next.js, cơ sở dữ liệu PostgreSQL, Nginx làm reverse proxy, tất cả chạy bằng Docker Compose. Hệ thống đã có sẵn lớp logging ứng dụng với ELK. Mục tiêu bảo mật là bổ sung thêm lớp giám sát ở tầng mạng, để thấy được cả những request tấn công mà ứng dụng không kịp ghi log, hoặc không ghi log. Em xin nói trước: trong bài này em tách bạch phần đã cấu hình trong mã nguồn và phần chưa kiểm chứng thực tế.

## Slide 2 – Tổng quan Suricata

Suricata là engine phát hiện và ngăn chặn xâm nhập mạng mã nguồn mở. Nó đọc gói tin từ card mạng, ghép thành luồng, giải mã giao thức tầng ứng dụng như HTTP, DNS, TLS, rồi so khớp với tập luật. Khi khớp luật thì sinh cảnh báo. Ở chế độ IDS, Suricata chỉ quan sát một bản sao lưu lượng và cảnh báo, không ảnh hưởng đường đi của gói tin. Ở chế độ IPS, gói tin đi qua Suricata, ví dụ qua NFQUEUE trên Linux, và luật có hành động drop sẽ thực sự chặn gói. Kết quả được ghi ra file eve.json, định dạng JSON mỗi dòng một sự kiện, rất thuận tiện để đẩy vào ELK.

## Slide 3 – Kiến trúc hệ thống

Đây là kiến trúc thực tế theo docker-compose. Client truy cập qua Nginx cổng 80. Nginx chuyển đường dẫn api và admin cho Django, còn lại cho Next.js. Django nói chuyện với PostgreSQL qua pgpool. Suricata chạy ở network mode host trên máy VM1, nghe card mạng và nhìn thấy lưu lượng đi vào Nginx; nó chỉ nhận một bản sao nên không nằm trên đường đi của request. Có hai nguồn log. Thứ nhất là log ứng dụng: Nginx và Django ghi JSON ra stdout, Filebeat đọc qua Docker. Thứ hai là cảnh báo của Suricata trong eve.json, chia sẻ cho Filebeat qua volume suricata_logs. Cả hai đi qua Logstash vào Elasticsearch, xem trên Kibana. Hai nguồn nối với nhau nhờ request_id giữa Nginx và Django, còn Suricata nối với Nginx bằng IP, URI và thời gian.

## Slide 4 – Vị trí và phương thức triển khai

Suricata chạy trong container jasonish/suricata 7.0, đặt network_mode host nên nhìn thấy card mạng thật của VM1, tên card cấu hình qua biến SURICATA_IFACE, ví dụ ens33. Container cần quyền NET_ADMIN và NET_RAW để bắt gói. Mặc định chạy chế độ IDS với tham số -i: đọc bản sao lưu lượng bằng af-packet, chỉ cảnh báo. Muốn chuyển sang IPS, đặt SURICATA_ARGS bằng -q 0 để Suricata nhận gói từ NFQUEUE, và thêm hai luật iptables đưa cổng 80 vào hàng đợi, ở chuỗi DOCKER-USER và INPUT. Tham số queue-bypass rất quan trọng: nếu Suricata chết thì gói vẫn đi, web không sập. Hai luật path traversal và scanner đã đặt sẵn là drop, nhưng ở chế độ IDS chúng chỉ ghi cảnh báo. Em chưa có kết quả thử nghiệm IPS thực tế được lưu lại.

## Slide 5 – Cấu hình Suricata

Cấu hình nằm ở file suricata.yaml, bản 7.0. HOME_NET đặt là dải 192.168.111.0/24, là mạng LAN của các VM. EXTERNAL_NET là mọi thứ ngoài HOME_NET. Interface trong af-packet ghi ens33; khi chạy bằng docker compose thì tham số dòng lệnh -i quyết định card mạng thực tế. Chỉ nạp một file luật duy nhất là local.rules, do em tự viết, không dùng bộ luật Emerging Threats. Đầu ra chính là eve-log ghi file eve.json, bật community-id để liên kết với công cụ khác. Có một điểm cần lưu ý: HTTP_PORTS chỉ là cổng 80, phù hợp vì hệ thống chưa dùng HTTPS.

## Slide 6 – Các tình huống tấn công có thể phát hiện

Bảng này nói về khả năng theo cấu hình, chưa phải kết quả thử nghiệm. SQL injection, XSS, path traversal và scanner có luật cụ thể trong local.rules. Brute force đăng nhập có luật đếm số POST vào api token, 5 lần trong 10 giây theo IP nguồn, và bên Django cũng có log đăng nhập thất bại cùng detection rule trên Kibana. Port scanning thì hiện chưa có luật nào, vì chỉ nạp local.rules; muốn phát hiện cần thêm luật hoặc bộ ET Open. Suricata cũng không thấy được nội dung HTTPS nếu có TLS, và luật dựa trên mẫu chuỗi có thể bị né bằng mã hóa hoặc biến đổi payload. Quan trọng nhất là kết hợp với log ứng dụng: Suricata thấy request độc hại, còn Django cho biết request đó có thành công hay không và do tài khoản nào.

## Slide 7 – Quy trình xử lý cảnh báo

Luồng xử lý gồm bảy bước. Lưu lượng mạng vào Suricata, Suricata so luật và ghi alert vào eve.json trong volume suricata_logs. Filebeat đọc file này bằng input filestream, parse từng dòng JSON vào trường suricata, gắn log_source là suricata, và loại bỏ mọi sự kiện không phải alert, nên flow, stats hay dns không vào ELK. Logstash nhận qua cổng 5044, gán kind là suricata để ghi vào data stream riêng library-logs-suricata, đồng thời sao chép src_ip sang trường ip và http.url sang uri để khớp với log Nginx. Elasticsearch lưu và giữ 30 ngày, Kibana dùng data view library-logs-* để tìm kiếm và dựng dashboard.

## Slide 8 – Giám sát và phân tích trên Kibana

Slide này là phương án đề xuất, không phải ảnh chụp hệ thống. Trong repo, tài liệu DASHBOARDS.md mới có bốn dashboard cho log ứng dụng, chưa có panel nào cho Suricata. Em đề xuất một dashboard gồm: số cảnh báo theo thời gian; top IP nguồn; phân loại theo signature; và bảng chi tiết có IP đích và cổng đích. Các truy vấn KQL ghi trên từng panel dựa trên các field mà pipeline tạo ra như log_source, suricata.alert.signature, suricata.src_ip. Để phân biệt với log ứng dụng, truy vấn Suricata lọc theo log_source là suricata, còn log ứng dụng dùng event.category.

## Slide 9 – Kiểm thử hệ thống

Đây là các kịch bản kiểm thử em đề xuất, chạy trong môi trường lab, từ một máy khác tới VM1, không chạy từ chính VM1 vì lưu lượng loopback không qua card mạng. Cột kết quả dự kiến là điều em kỳ vọng theo cấu hình. Cột kết quả thực tế hiện chưa có vì trong repo chưa có log hay ảnh chụp ghi nhận các lần thử này; em sẽ điền sau khi chạy. Một điểm đáng chú ý: quét cổng dự kiến sẽ không sinh cảnh báo vì chưa có luật port scan, và đó là một kết quả có giá trị, chỉ ra điểm cần cải thiện.

## Slide 10 – Đánh giá

Ưu điểm của Suricata là nhìn được lưu lượng HTTP độc lập với ứng dụng, tức là thấy cả request mà Django không ghi log, có cơ chế luật linh hoạt và xuất EVE JSON dễ tích hợp. Hạn chế: chỉ có sáu luật tự viết nên phạm vi hẹp, chưa phát hiện port scan, mù với HTTPS nếu sau này bật TLS, chế độ IPS có rủi ro chặn nhầm, và Suricata không biết ứng dụng xử lý request thành công hay không. Việc tích hợp với hệ thống logging hiện tại khá gọn vì dùng chung Filebeat và Logstash. Điểm cần cải thiện: chạy kiểm thử có bằng chứng, thêm bộ luật ET Open, luật port scan, dashboard Suricata, và xử lý TLS.

## Slide 11 – Kết luận

Tóm lại, Suricata bổ sung lớp giám sát mạng cho hệ thống quản lý thư viện: đã có cấu hình IDS, sáu luật web, đường ống log vào ELK và khả năng chuyển sang IPS. Giá trị lớn nhất nằm ở việc kết hợp Network IDS với Application Logging: một bên thấy gói tin tấn công, bên kia biết người dùng và kết quả xử lý, nối với nhau qua IP, URI và request_id. Phần còn thiếu là bằng chứng thực nghiệm. Hướng phát triển tiếp theo là chạy kiểm thử và lưu kết quả, bổ sung luật và dashboard, thêm detection rule cho alert Suricata, và xử lý HTTPS. Em xin cảm ơn thầy cô và các bạn đã lắng nghe.

