"""Decode a single Hysteria 2 share URL read from the terminal."""
import ipaddress
import json
import re
import sys
from urllib.parse import parse_qsl, unquote, urlsplit


def parse(link):
    if not link or len(link) > 8192 or any(ord(c) < 32 or ord(c) == 127 for c in link):
        raise ValueError
    uri = urlsplit(link)
    if uri.scheme not in ("hy2", "hysteria2") or uri.path not in ("", "/"):
        raise ValueError
    auth, sep, endpoint = uri.netloc.rpartition("@")
    if not sep or not auth or "@" in auth or not uri.hostname or endpoint.endswith(":"):
        raise ValueError
    if re.search(r"%(?![0-9A-Fa-f]{2})", auth + uri.query):
        raise ValueError
    password = unquote(auth, errors="strict")
    host = str(ipaddress.ip_address(uri.hostname))
    port = uri.port if uri.port is not None else 443
    if not port or "%" in host or not re.fullmatch(r"(?:\[[\da-fA-F:.\]]+\]|[\d.]+)(?::\d+)?", endpoint):
        raise ValueError
    options = {}
    for name, value in parse_qsl(uri.query, keep_blank_values=True, errors="strict", max_num_fields=24):
        name = name.lower()
        if name in options or name not in {"alpn", "sni", "insecure", "allowinsecure", "pinsha256"}:
            raise ValueError
        options[name] = value
    sni = options.get("sni", "")
    if any(ord(c) < 32 or ord(c) == 127 for c in password + sni):
        raise ValueError
    if sni and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.-]{0,252}", sni):
        raise ValueError
    if options.get("alpn", "h3") != "h3":
        raise ValueError
    digest = options.get("pinsha256", "").replace(":", "").lower()
    if digest and not re.fullmatch(r"[0-9a-f]{64}", digest):
        raise ValueError
    for flag in ("insecure", "allowinsecure"):
        value = options.get(flag, "0").lower()
        if value not in ("0", "false") and not (digest and value in ("1", "true")):
            raise ValueError
    return dict(type="hysteria2", server=host, port=port, secret=password, sni=sni,
                digest=digest, family="auto", pin="")


if __name__ == "__main__":
    try:
        json.dump(parse(sys.stdin.readline().strip()), sys.stdout)
    except ValueError:
        sys.exit("Invalid link. Use a single Hydrogen Hysteria 2 IP link with a certificate pin or trusted TLS.")
