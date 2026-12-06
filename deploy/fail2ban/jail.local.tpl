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
