[DEFAULT]
# LAN lab khong bi ban (neu khong may demo tan cong mat ket noi). Xoa dong LAN de test ban that.
ignoreip = 127.0.0.1/8 192.168.111.0/24

[suricata-local]
enabled  = true
filter   = suricata-local
logpath  = @EVE@
maxretry = 3
findtime = 10m
bantime  = 10m
# Cong publish cua Docker di qua FORWARD/DOCKER-USER chu khong qua INPUT -> ban o ca hai.
banaction = iptables-allports[name=f2b-docker, chain=DOCKER-USER]
action    = %(banaction)s
            iptables-allports[name=f2b-input, chain=INPUT]
            f2b-blocklog[name=suricata-local, chain=f2b-f2b-docker]

# Brute-force dang nhap qua HTTPS: Suricata khong doc duoc TLS nen doc log Nginx.
# ignoreip chi gom 3 VM (khong bo ca LAN) de test tu may khac van bi ban that.
# bantime ngan (1m) de demo: ban xong tu go sau 1 phut.
# Chi chan DOCKER-USER (cong web cua Docker), KHONG chan INPUT -> khong mat SSH.
[nginx-login]
enabled  = true
filter   = nginx-login
logpath  = @LOGIN@
maxretry = 5
findtime = 1m
bantime  = 1m
ignoreip = 127.0.0.1/8 192.168.111.136 192.168.111.140 192.168.111.142
banaction = iptables-allports[name=f2b-login, chain=DOCKER-USER]
action    = %(banaction)s
            f2b-blocklog[name=nginx-login, chain=f2b-f2b-login]
