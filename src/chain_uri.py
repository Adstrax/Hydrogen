"""Decode a supported next-hop share URL read from the terminal."""
import ipaddress
import base64
import json
import re
import sys
from uuid import UUID
from urllib.parse import parse_qsl, unquote, urlsplit


def parse(link):
    if not link or len(link) > 8192 or any(ord(c) < 32 or ord(c) == 127 for c in link):
        raise ValueError
    uri = urlsplit(link)
    if uri.scheme == "vmess":
        data = json.loads(base64.b64decode(link[8:] + "=" * (-len(link[8:]) % 4)))
        host = str(ipaddress.ip_address(data["add"]))
        if (data.get("net", "tcp") != "tcp" or data.get("tls", "") or
                int(data.get("aid", 0)) != 0 or data.get("type", "none") not in ("none", "")):
            raise ValueError
        port = int(data["port"])
        if not 1 <= port <= 65535:
            raise ValueError
        UUID(data["id"])
        return dict(type="vmess", server=host, port=port, secret=data["id"],
                    sni="", digest="", family="auto", pin="")
    if uri.scheme in ("trojan", "tuic"):
        auth, sep, endpoint = uri.netloc.rpartition("@")
        if not sep or not auth or not uri.hostname:
            raise ValueError
        host = str(ipaddress.ip_address(uri.hostname))
        options = dict(parse_qsl(uri.query, keep_blank_values=True))
        port = uri.port or 443
        if not 1 <= port <= 65535 or uri.path not in ("", "/"):
            raise ValueError
        if uri.scheme == "trojan":
            if options.get("security", "tls") != "tls" or options.get("type", "tcp") != "tcp":
                raise ValueError
            return dict(type="trojan", server=host, port=port, secret=unquote(auth),
                        sni=options.get("sni", ""), digest="", family="auto", pin="")
        uuid, sep, password = auth.partition(":")
        if not sep or options.get("alpn", "h3") != "h3":
            raise ValueError
        UUID(uuid)
        return dict(type="tuic", server=host, port=port, uuid=uuid,
                    secret=unquote(password), sni=options.get("sni", ""), digest="", family="auto", pin="")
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
    except (ValueError, KeyError, TypeError, UnicodeError, json.JSONDecodeError, base64.binascii.Error):
        sys.exit("Invalid or unsupported node URL. Supported: Hysteria 2, VMess TCP, Trojan TCP, TUIC.")
