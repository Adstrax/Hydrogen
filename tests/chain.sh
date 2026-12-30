#!/usr/bin/env bash
# Local-only integration test. Two QUIC listeners plus an HTTP origin on loopback.
set -eo pipefail
umask 077
is_sh_dir=$PWD
source src/core.sh
source src/chain.sh
is_core_bin=${1:-/etc/hydrogen/bin/sing-box}
is_core_dir=$(mktemp -d)
is_conf_dir=$is_core_dir/conf
is_config_json=$is_core_dir/config.json
active=$is_conf_dir/hydrogen-chain.json
saved=$is_core_dir/chain.disabled
mkdir "$is_conf_dir"
cleanup() {
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$is_core_dir"
}
trap cleanup EXIT
err() { echo "$*" >&2; exit 1; }
chain_service() { return 1; }
url_qr() { echo 'relay link'; }
# Windows Git Bash uses native jq, which writes CRLF by default.
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
    export MSYS2_ARG_CONV_EXCL=/CN=
    jq() { command jq -b "$@"; }
    flock() { return 0; }
fi
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost \
    -addext 'subjectAltName=DNS:localhost' -keyout "$is_core_dir/key" -out "$is_core_dir/cert" 2>/dev/null
pin=$(openssl x509 -in "$is_core_dir/cert" -pubkey -noout | openssl pkey -pubin -outform DER | openssl dgst -sha256 -binary | openssl base64 -A)
printf '%s\n' '{"dns":{},"outbounds":[{"type":"direct","tag":"direct"}]}' > "$is_config_json"
for port in 40161 40162; do
    jq -n --argjson port "$port" --arg dir "$is_core_dir" '{
        inbounds:[{type:"hysteria2",listen:"127.0.0.1",listen_port:$port,
        users:[{password:("secret-"+($port|tostring))}],
        tls:{enabled:true,key_path:($dir+"/key"),certificate_path:($dir+"/cert"),alpn:["h3"]}}]
    }' > "$is_core_dir/$port.json"
done
cp "$is_core_dir/40161.json" "$is_conf_dir/Hysteria2-40161.json"
# Direct access returns a different value. Only B rewrites the origin port.
jq '.route.rules=[{ip_cidr:["127.0.0.1/32"],action:"route-options",override_port:40163}]' \
    "$is_core_dir/40162.json" >"$is_core_dir/exit.json"
uuid=00a49580-21f6-4632-a77d-e50648b8a1c1
for fixture in "2|192.0.2.2|443|$uuid||1|y" "3|192.0.2.2|443|pw|example.net||2|y" \
    "4|2001:db8::2|443|$uuid|pw|example.net||3|y" \
    "5|192.0.2.2|51820|10.0.0.2/32|AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=|AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAI=|1|y"; do
    chain add <<<"${fixture//|/$'\n'}"
done
chain add <<< $'1\n127.0.0.1\n40162\nsecret-40162\nlocalhost\n'"$pin"$'\n1\ny'
test -f "$saved"
chain enable
test -f "$active"
chain status | grep -F 'Enabled'
chain disable
test -f "$saved"
test ! -e "$active"
chain enable
# Simulate one restart failure and check that the original profile is restored.
chain_service() {
    if [[ $1 == restart && ! -e $is_core_dir/retried ]]; then
        touch "$is_core_dir/retried"
        return 1
    fi
    return 0
}
if chain disable; then err "Restart failure was ignored."; fi
test -f "$active"
test ! -f "$saved"
test -f "$is_core_dir/retried"
# Reject an invalid replacement before changing the running configuration.
if chain add <<< $'2\n127.0.0.1\n443\nbad-uuid\n\n1\ny' >/dev/null 2>&1; then exit 1; fi
jq -e '.outbounds[0].type=="hysteria2"' "$active" >/dev/null
"$is_core_bin" run -c "$is_core_dir/exit.json" >"$is_core_dir/b.log" 2>&1 &
exit_pid=$!
"$is_core_bin" run -c "$is_config_json" -C "$is_conf_dir" >"$is_core_dir/a.log" 2>&1 &
relay_pid=$!
# A loopback-only HTTP origin returns the expected IP as the probe response.
"${2:-node}" -e 'const http=require("http")
    for(const port of [40163,40164])
        http.createServer((req,res)=>res.end(port===40163?"127.0.0.1":"direct")).listen(port,"127.0.0.1")' &
origin_pid=$!
for attempt in {1..50}; do
    kill -0 "$relay_pid" "$exit_pid" "$origin_pid" || err "Test process exited before startup."
    if command curl -q -fsS --noproxy '*' http://127.0.0.1:40164/ip >/dev/null 2>&1; then break; fi
    sleep 0.1
done
sleep 0.5
curl() {
    command curl "${@:1:$#-1}" http://127.0.0.1:40164/ip
}
test "$(command curl -q -fsS --noproxy '*' http://127.0.0.1:40164/ip)" = direct
chain test
kill "$exit_pid"
wait "$exit_pid" || true
if chain test >"$is_core_dir/offline.log" 2>&1; then err "The offline exit unexpectedly passed."; fi
grep -F 'Exit request failed' "$is_core_dir/offline.log"
chain disable
chain remove <<< y
test ! -e "$active"
test ! -e "$saved"
echo 'Chain validation passed.'
