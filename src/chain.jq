# Read secrets from stdin so they stay out of process arguments.
. as $p |
{tag:"hy-residential", type:$p.type, server:$p.server, server_port:$p.port} as $base |
({enabled:true,server_name:$p.sni} +
  (if $p.pin != "" then {certificate_public_key_sha256:[$p.pin]} else {} end)) as $tls |
{final:$base.tag, rules:[]} as $route |
(if $p.family == "auto" then $route else
  $route | .rules = [
    {action:"resolve",strategy:("ipv"+$p.family+"_only"),server:"hy-local"},
    {ip_version:(if $p.family=="4" then 6 else 4 end),action:"reject"}
  ]
end) as $routing |
{route:$routing, dns:{servers:[{type:"local",tag:"hy-local"}]}} |
if $p.type == "wireguard" then
  .endpoints=[{type:"wireguard",tag:$base.tag,system:false,address:($p.address|split(",")),
    private_key:$p.secret,peers:[{address:$p.server,port:$p.port,public_key:$p.peer,
    allowed_ips:["0.0.0.0/0","::/0"]}]}]
else
  .outbounds=[$base + (if $p.type == "vmess" then {uuid:$p.secret,security:"auto"}
    elif $p.type == "tuic" then {uuid:$p.uuid,password:$p.secret,congestion_control:"bbr"}
    else {password:$p.secret} end)
    + (if $p.type == "trojan" or $p.sni != "" then {tls:$tls} else {} end)
    + (if $p.type=="hysteria2" or $p.type=="tuic" then {tls:($tls + {alpn:["h3"]})} else {} end)]
end
