# Hydrogen URLs carry a leaf certificate digest. sing-box pins the public key.
# Retrieve the peer certificate before sending credentials and verify the digest.
chain_import_profile() {
    local link server port sni digest remote cert_hash public_pin
    read -rp 'Paste residential or next-hop node URL: ' link || return 1
    printf '%s\n' "$link" | python3 "$is_sh_dir/src/chain_uri.py" >"$work/parsed" || return 1
    unset link
    server=$(jq -r .server "$work/parsed") || return 1
    port=$(jq -r .port "$work/parsed") || return 1
    sni=$(jq -r .sni "$work/parsed") || return 1
    digest=$(jq -r .digest "$work/parsed") || return 1
    if [[ $(jq -r .type "$work/parsed") == hysteria2 && $digest ]]; then
        local args=(-quic -alpn h3 -showcerts)
        [[ $sni ]] && args+=(-servername "$sni")
        remote=$server
        [[ $server == *:* ]] && remote="[$server]"
        printf 'Verifying the second-hop certificate over UDP...\n'
        if ! openssl s_client -help 2>&1 | grep -q -- '-quic '; then
            err "OpenSSL with QUIC support is required. Use manual configuration with hy chain pin on B."
        fi
        timeout 10 openssl s_client "${args[@]}" -connect "$remote:$port" </dev/null \
            >"$work/handshake" 2>"$work/tls.log" || true
        openssl x509 -in "$work/handshake" -out "$work/peer.pem" 2>/dev/null ||
            err "No certificate received. Check B's UDP port and firewall."
        cert_hash=$(openssl x509 -in "$work/peer.pem" -outform DER | openssl dgst -sha256 -binary | od -An -v -tx1 | tr -d ' \r\n') || return 1
        [[ ${cert_hash,,} == "$digest" ]] || err "Certificate fingerprint mismatch. Copy a fresh link from B."
        public_pin=$(openssl x509 -in "$work/peer.pem" -pubkey -noout |
            openssl pkey -pubin -outform DER | openssl dgst -sha256 -binary | openssl base64 -A) || return 1
        [[ $public_pin ]] || return 1
    fi
    jq --arg pin "$public_pin" '.pin=$pin' "$work/parsed" |
        jq -f "$is_sh_dir/src/chain.jq" >"$work/profile" || return 1
}

# Verify the pending outbound without restarting or rerouting current clients.
chain_preflight() (
    local candidate="$work/candidate.json"
    jq '. + {inbounds:[]}' "$work/profile" >"$candidate" || return 1
    chain_test "$1" "$candidate"
)
