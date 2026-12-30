# The enabled profile is loaded with the other sing-box fragments.
# Keep disabled credentials outside the service configuration directory.
chain_service() {
    if [[ $is_systemd ]]; then
        systemctl "$1" "$is_service"
    else
        [[ $1 == is-active ]] && set -- status
        rc-service "$is_service" "$1"
    fi
}

chain_status() {
    local state=Disabled profile=$saved
    if [[ -f $active ]]; then
        state=Enabled
        profile=$active
    fi
    printf '\n-------------- Chain status --------------\n'
    local green=$'\033[32m' red=$'\033[31m' reset=$'\033[0m' color=$red
    if [[ $state == Enabled ]]; then color=$green; fi
    printf '  %-20s %b%s%b\n' "Chain proxy" "$color" "$state" "$reset"
    if [[ -f $profile ]]; then
        printf '  %-20s %s\n' "Relay ports" "$(jq -sr '[.[].inbounds[]? | .listen_port] | join(", ")' "$is_conf_dir"/*.json)"
        jq -r '(.outbounds[0] // .endpoints[0]) as $hop |
            "  Second hop           \($hop.server // $hop.peers[0].address)",
            "  Protocol             \($hop.type)",
            "  Port                 \($hop.server_port // $hop.peers[0].port)",
            "  Outbound IP          \(.route.rules[0].strategy // "auto")"' "$profile"
        local service=Stopped
        chain_service is-active >/dev/null && service=Running
        color=$red; [[ $service == Running ]] && color=$green
        printf '  %-20s %b%s%b\n' "Service" "$color" "$service" "$reset"
    else
        echo '  Second hop           Unconfigured'
    fi
    printf '%s\n' '------------------------------------------'
}

chain_configure() {
    local kind server port secret sni pin family uuid address peer choice confirm
    printf '\n-------------- Second-hop config --------------\n'
    show_list "Hysteria 2" "VMess (TCP)" "Trojan" "TUIC" "WireGuard"
    read -rp 'Select protocol [1-5]: ' choice || return 1
    case $choice in
        1) kind=hysteria2 ;;
        2) kind=vmess ;;
        3) kind=trojan ;;
        4) kind=tuic ;;
        5) kind=wireguard ;;
        *) err "Invalid protocol." ;;
    esac
    read -rp 'Residential VPS IP (without brackets): ' server || return 1
    [[ $server =~ ^[0-9a-fA-F:]+$ && $server == *:* || $server =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || err "Enter a residential IPv4 or IPv6 address."
    if [[ $server == *.* ]]; then
        jq -en --arg ip "$server" '$ip | split(".") | all(.[]; test("^(0|[1-9][0-9]{0,2})$") and tonumber <= 255)' >/dev/null || err "Invalid IPv4 address."
    fi
    read -rp 'Server port [443]: ' port || return 1
    port=${port:-443}
    [[ $port =~ ^[1-9][0-9]{0,4}$ && $port -le 65535 ]] || err "Invalid server port."
    if [[ $kind == wireguard ]]; then
        read -rp 'Local tunnel addresses (CIDRs, comma separated): ' address || return 1
        read -rp 'Residential peer public key: ' peer || return 1
        [[ $address && $peer ]] || err "Provide tunnel addresses and the peer public key."
        read -rsp 'Relay private key: ' secret || return 1
    elif [[ $kind == vmess ]]; then
        read -rsp 'VMess UUID: ' secret || return 1
    else
        if [[ $kind == tuic ]]; then
            read -rp 'TUIC UUID: ' uuid || return 1
            [[ $uuid ]] || err "UUID required."
        fi
        read -rsp 'Password: ' secret || return 1
    fi
    printf '\n'
    [[ $secret ]] || err "Credentials required."
    if [[ $kind == vmess || $kind == tuic ]]; then
        local id=$uuid
        [[ $kind == vmess ]] && id=$secret
        [[ $id =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]] || err "Invalid UUID."
    fi
    if [[ $kind != wireguard ]]; then
        read -rp 'TLS server name (leave empty for plain VMess or IP certificate): ' sni || return 1
        if [[ $kind != vmess || $sni ]]; then
            read -rp 'TLS public key pin (base64 SPKI, blank for trusted CA): ' pin || return 1
        fi
    fi
    show_list "Auto" "IPv4 only" "IPv6 only"
    read -rp 'Destination IP version [1-3, default 1]: ' choice || return 1
    case $choice in
        1|'') family=auto ;;
        2) family=4 ;;
        3) family=6 ;;
        *) err "Invalid IP version." ;;
    esac
    printf 'Second hop: %s  %s  port %s\n' "$kind" "$server" "$port"
    read -rp 'Save this chain? [y/N]: ' confirm || return 1
    [[ $confirm == [yY] ]] || return 1
    jq -Rn --arg type "$kind" --arg server "$server" --argjson port "$port" \
        --arg sni "$sni" --arg pin "$pin" --arg family "$family" --arg uuid "$uuid" \
        --arg address "$address" --arg peer "$peer" \
        '$ARGS.named + {secret:input}' <<<"$secret" |
        jq -f "$is_sh_dir/src/chain.jq" >"$work/profile" || return 1
    chmod 600 "$work/profile" || return 1
}

chain_apply() {
    local action=$1 target=$saved previous= running=0
    [[ -f $saved ]] && previous=$saved
    [[ -f $active ]] && previous=$active
    case $action in
        import)
            chain_service is-active >/dev/null || err "Start Hydrogen before importing."
            chain_import_profile || return 1
            target=$active
            ;;
        add|configure)
            chain_configure || return 1
            [[ $previous == "$active" ]] && target=$active
            ;;
        enable|disable|remove)
            [[ $previous ]] || err "Configure a second hop first."
            [[ $action == enable ]] && target=$active
            [[ $action == remove ]] && target=
            [[ $target == "$previous" ]] && return 0
            cp "$previous" "$work/profile" || return 1
            ;;
    esac
    mkdir "$work/conf" || return 1
    cp -a "$is_conf_dir/." "$work/conf/" || return 1
    rm -f "$work/conf/hydrogen-chain.json" || return 1
    if [[ $target ]]; then
        "$is_core_bin" check -c "$work/profile" || return 1
        if [[ $target == "$active" ]]; then
            cp "$work/profile" "$work/conf/hydrogen-chain.json" || return 1
        fi
    fi
    "$is_core_bin" check -c "$is_config_json" -C "$work/conf" || return 1
    if [[ $action == import ]]; then
        printf 'Checking the residential exit before switching...\n'
        chain_preflight "$expected_exit" || return 1
    fi
    if [[ $previous ]]; then
        cp "$previous" "$work/old" || return 1
    fi
    if [[ $previous == "$active" || $target == "$active" ]]; then
        chain_service is-active >/dev/null && running=1
    fi
    if [[ $target ]]; then
        mv -f "$work/profile" "$target" || return 1
    fi
    if [[ $previous && $previous != "$target" ]]; then
        rm -f "$previous" || { [[ $target ]] && rm -f "$target"; return 1; }
    fi
    if (( running )); then
        if ! chain_service restart || ! chain_service is-active >/dev/null ||
            { [[ $action == import ]] && ! chain_test "$expected_exit"; }; then
            if [[ $previous ]]; then
                mv -f "$work/old" "$previous" || err "Restore failed. Check the service configuration."
            fi
            [[ $target && $target != "$previous" ]] && rm -f "$target"
            chain_service restart || err "Could not restart the previous configuration."
            err "Service or exit verification failed. Restored the previous configuration."
        fi
    fi
    chain_status
}

# Probe through the running relay's local Hysteria 2 listener and its real route.
chain_test() (
    local inbound proxy_port client_pid observed expected candidate=$2
    [[ -f $active || $candidate ]] || err "Enable chain proxy before testing."
    chain_service is-active >/dev/null || err "Start Hydrogen first."
    inbound=$(jq -sc '[.[].inbounds[]? | select(.type=="hysteria2")][0] // empty' "$is_conf_dir"/*.json)
    [[ $inbound ]] || err "Add a Hysteria 2 inbound to run the exit test."
    proxy_port=$(shuf -i 20000-60000 -n 1) || return 1
    # The test client only connects to loopback. Its SOCKS listener uses a one-time password.
    local token
    token=$(openssl rand -hex 16) || return 1
    jq --arg token "$token" --argjson port "$proxy_port" '{
        inbounds:[{type:"socks",listen:"127.0.0.1",listen_port:$port,users:[{username:"test",password:$token}]}],
        outbounds:[{type:"hysteria2",server:(if .listen=="::" then "::1" else "127.0.0.1" end),
        server_port:.listen_port,password:.users[0].password,tls:{enabled:true,insecure:true,alpn:["h3"]}}]
    }' <<<"$inbound" >"$work/client.json" || return 1
    if [[ $candidate ]]; then
        jq --slurpfile proxy "$work/client.json" '.inbounds=$proxy[0].inbounds' "$candidate" >"$work/preview.json" || return 1
        candidate=$work/preview.json
    fi
    "$is_core_bin" run -c "${candidate:-$work/client.json}" >"$work/probe.log" 2>&1 &
    client_pid=$!
    trap 'kill "$client_pid" 2>/dev/null || true; wait "$client_pid" 2>/dev/null || true' EXIT
    local attempt
    for attempt in {1..50}; do
        kill -0 "$client_pid" 2>/dev/null || err "Local test client failed to start."
        (exec 3<>"/dev/tcp/127.0.0.1/$proxy_port") 2>/dev/null && break
        sleep 0.1
    done
    expected=$(jq -r '.outbounds[0].server // .endpoints[0].peers[0].address' "${candidate:-$active}")
    printf '\n-------------- Residential exit test --------------\n'
    printf '  Expected exit       %s\n' "${1:-$expected}"
    observed=$(curl -q -fsS --max-time 15 --noproxy '' --proxy "socks5h://127.0.0.1:$proxy_port" \
        --config - https://api64.ipify.org <<<"proxy-user = \"test:$token\"") || err "Exit request failed."
    printf '  Observed exit       %s\n' "$observed"
    [[ $observed == "${1:-$expected}" ]] || err "Exit differs from the expected IP. Check NAT or the selected address family."
    printf '  Result              Passed\n'
)

chain() (
    umask 077
    local active="$is_conf_dir/hydrogen-chain.json" saved="$is_core_dir/chain.disabled"
    local action=${1:-menu} work confirm expected_exit=$2
    set -o pipefail
    if [[ $action == pin ]]; then
        set -o pipefail
        openssl x509 -in "$is_core_dir/bin/tls.cer" -pubkey -noout |
            openssl pkey -pubin -outform DER | openssl dgst -sha256 -binary | openssl base64 -A || return 1
        printf '\n'
        return
    fi
    if [[ $action == menu ]]; then
        printf '\n'
        printf 'Paste the residential or next-hop node URL, then press Enter.\nPress Enter alone to open chain options.\n'
        read -r relay_link || return 1
        if [[ $relay_link ]]; then
            chain import <<<"$relay_link"
            return
        fi
        printf '%s\n' '-------------- Chain proxy --------------'
        show_list "Enable chain proxy" "Disable chain proxy" "Configure chain proxy" \
            "Test actual exit" "View chain status" "Remove chain proxy" "Show relay share URL"
        printf '%s\n' '-----------------------------------------'
        read -rp 'Select [1-7]: ' action || return 1
    fi
    case $action in
        import) load chain_import.sh ;;
        5|status) chain_status; return ;;
        7|url) url_qr url "$2" "$3"; return ;;
        1|enable) action=enable ;;
        2|disable) action=disable ;;
        3|configure|add) action=add ;;
        4|test) action=test ;;
        6|remove)
            read -rp 'Remove the chain proxy and restore direct access? [y/N]: ' confirm || return 1
            [[ $confirm == [yY] ]] || return 1
            action=remove
            ;;
        *) err "Usage: hy chain [import|add|enable|disable|test|status|remove|url|pin]" ;;
    esac
    work=$(mktemp -d "$is_core_dir/.chain.XXXXXXXX") || return 1
    trap 'rm -rf -- "$work"' EXIT
    exec 9>"$is_core_dir/chain.lock" || return 1
    flock -n 9 || err "Another chain operation is running. Install util-linux if flock is missing."
    if [[ $action == test ]]; then
        chain_test "$2"
        return
    fi
    chain_apply "$action" || return 1
    exec 9>&-
    if [[ $action == import ]]; then
        url_qr url 'Hysteria2-' "$3"
    elif [[ $action == enable ]]; then
        url_qr url "$2" "$3"
    fi
)
