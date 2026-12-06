global_defs {
    router_id @ROUTER_ID@
    enable_script_security
    script_user keepalived_script
}
vrrp_script chk_nginx {
    script "/etc/keepalived/check_nginx.sh"
    interval 2
    fall 2
    rise 2
    weight -30
}
vrrp_instance VI_1 {
    state @STATE@
    interface @IFACE@
    virtual_router_id 51
    priority @PRIORITY@
    advert_int 1
    unicast_src_ip @SRC_IP@
    unicast_peer {
        @PEER_IP@
    }
    authentication {
        auth_type PASS
        auth_pass @PASS@
    }
    virtual_ipaddress {
        @VIP@/24
    }
    track_script {
        chk_nginx
    }
}
