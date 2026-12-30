show_help() {
    case $1 in
    api | x25519 | tls | run | uuid | version)
        $is_core_bin help $1 ${@:2}
        ;;
    *)
        [[ $1 ]] && warn "Unknown option '$1'"
        msg "$is_core_name script $is_sh_ver by $author"
        msg "Usage: hy [options]... [args]... "
        msg
        help_info=(
            "Basics:"
            "   chain [import|add|enable|disable|test|status|remove|url]  Manage the residential exit"
            "   v, version                                      Show the current version"
            "   ip                                              Show the detected public IP address"
            "   pbk                                             Equivalent to hy generate reality-keypair"
            "   get-port                                        Find an available port"
            "   ss2022                                          Generate a Shadowsocks 2022 password\n"
            "Configs:"
            "   a, add [protocol] [args... | auto]              Add Configs"
            "   c, change [name] [option] [args... | auto]      Edit Configs"
            "   d, del [name]                                   Delete Configs**"
            "   i, info [name]                                  View Configs"
            "   qr [name] [endpoint]                            Show a local QR code"
            "   url [name] [endpoint]                           Show the share URL"
            "   log                                             Logs"
            # "   logerr                                          Show the error log\n"
            "Edit:"
            # "   dp, dynamicport [name] [start | auto] [end]     Change port range"
            "   full [name] [...]                               Change multiple parameters"
            "   id [name] [uuid | auto]                         Change UUID"
            "   host [name] [domain]                            Change domain"
            "   port [name] [port | auto]                       Change port"
            "   path [name] [path | auto]                       Change path"
            "   passwd [name] [password | auto]                 Change password"
            "   key [name] [Private key | auto] [Public key]    Change key pair"
            # "   type [name] [type | auto]                       Change header type"
            "   method [name] [method | auto]                   Change encryption method"
            "   sni [name] [ ip | domain]                       Change serverName"
            # "   seed [name] [seed | auto]                       Change mKCP seed"
            "   new [name] [...]                                Change protocol"
            "   web [name] [domain]                             Change masquerade site\n"
            "Advanced:"
            "   dns [...]                                       Configure DNS"
            "   dd, ddel [name...]                              Delete multiple configs**"
            "   fix [name]                                      Repair a config"
            "   fix-all                                         Repair all configs"
            "   fix-caddyfile                                   Repair Caddyfile"
            "   fix-config.json                                 Repair config.json"
            "   import                                          Import Xray/V2Ray script configs\n"
            "Management:"
            "   un, uninstall                                   Uninstall"
            "   u, update [core | sh | caddy] [ver]             Update"
            "   U, update.sh                                    Update script"
            "   s, status                                       Service status"
            "   start, stop, restart [caddy]                    Start, stop or restart the service"
            "   t, test                                         Test run"
            "   reinstall                                       Reinstall the manager from its release\n"
            "Testing:"
            # "   client, genc [name]                             Show client JSON for reference"
            "   debug [name]                                    Show diagnostic information"
            "   gen [...]                                       Print generated JSON without creating a file"
            "   no-auto-tls [...]                               Equivalent to add with automatic TLS disabled"
            # "   xapi [...]                                      Equivalent to $is_core api using the running $is_core_name service\n"
            "Other:"
            "   bbr                                             Enable BBR if supported"
            "   bin [...]                                       Run a $is_core_name command, for example: hy bin help"
            "   [...] [...]                                     Forward $is_core_name commands, for example: $is_core_name generate uuid"
            "   h, help                                         Show this help\n"
        )
        for v in "${help_info[@]}"; do
            msg "$v"
        done
        msg "Commands del and ddel delete configs without prompting."
        msg "Report issues at $(msg_ul https://github.com/${is_sh_repo}/issues) "
        msg "Upstream documentation $(msg_ul https://233boy.com/$is_core/$is_core-script/)"
        ;;

    esac
}

about() {
    unset c n m s b
    msg
    msg "Website: $(msg_ul https://233boy.com)"
    msg "Channel: $(msg_ul https://t.me/tg2333)"
    msg "Upstream chat: $(msg_ul https://t.me/tg233boy)"
    msg "Hydrogen repository: $(msg_ul https://github.com/${is_sh_repo})"
    msg "Twitter: $(msg_ul https://twitter.com/ai233boy)"
    msg "$is_core_name site: $(msg_ul https://sing-box.sagernet.org/)"
    msg "$is_core_name core: $(msg_ul https://github.com/${is_core_repo})"
    msg
}
