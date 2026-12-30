# Hydrogen

Hydrogen is an English-language fork of 233boy's sing-box installer and manager.
The management command is `hy`. A fresh installation starts with one Hysteria 2
inbound. The project downloads the sing-box core from SagerNet.

## Install on Ubuntu

Install the latest stable release on your VPS:

```bash
curl -fsSL https://github.com/Adstrax/Hydrogen/releases/latest/download/install.sh | sudo bash
```

Open the management menu with `sudo hy`.

To install from a checkout, run:

```bash
git clone https://github.com/Adstrax/Hydrogen.git
cd Hydrogen
sudo bash install.sh --local-install
```

The installer prints the generated node and its UDP port. Allow that UDP port
in the VPS firewall and any provider firewall. The installer does not configure
provider firewall rules. Keep the credentials and certificate fingerprint private.

Hydrogen stores its sing-box configuration in `/etc/hydrogen`, logs in
`/var/log/hydrogen`, and uses the `hydrogen` service. Optional Caddy-backed
protocols can also use TCP ports 80/443.

## IPv4 and IPv6 links

Run `sudo hy info` to get the configuration name. Use the same Hysteria 2
configuration to generate links for separate public addresses.

```bash
sudo hy url Hysteria2-12345 192.0.2.10
sudo hy url Hysteria2-12345 2001:db8::10
```

Replace the example name and addresses. The existing certificate fingerprint
and credentials are reused. Verify each address with a Hysteria 2 client from the
network you will use. The optional endpoint also works with `hy qr` for local
QR code generation.

Use `sudo hy update core` for sing-box and `sudo hy update sh` for Hydrogen.
The fork tracks upstream's sing-box protocols. The VMess + mKCP deployment
described separately is outside this installer's supported setup.

## Chain proxy (menu 9)

Connect v2rayN or v2rayNG to relay A. Hydrogen routes proxy requests received
by A to an existing residential server B. All managed proxy inbounds share this
setting. B needs a working server or WireGuard peer and an Internet exit.
For two Hydrogen servers, install B first, leave its chain disabled, and allow
its Hysteria 2 UDP port from A. Copy B's complete Hysteria 2 share URL. On A,
choose menu (9), paste the URL, and press Enter. The link remains visible while
you paste it. Hydrogen parses it, verifies
the pinned certificate over QUIC, tests the residential exit, and only then
activates the chain and prints A's share URL. Any failure restores the previous
configuration. VMess TCP, Trojan TCP, and TUIC URLs are also accepted when their
settings match the supported outbound options. The Hysteria 2 URL should contain `pinSHA256` so the certificate is checked
before the password is used.

On A, open `sudo hy` and choose (9), or use the commands below.

```bash
sudo hy chain import
sudo hy chain enable
sudo hy chain status
sudo hy chain test
sudo hy chain url Hysteria2-12345 192.0.2.10
```

Enter B's unbracketed IP, port, credentials and TLS settings. Use a trusted
certificate with its matching server name or the verified public key pin.
Choose Hysteria 2, VMess TCP, Trojan, TUIC or a userspace WireGuard peer.
For WireGuard, configure the relay tunnel CIDRs and the peer's routing and NAT
on B. IPv4-only and IPv6-only resolve destination names on A and reject the
other destination family. Auto lets the exit resolve proxied names.

Saving the first profile leaves it disabled. Enabling applies it and prints
the relay link. Replace the sample config name and IP above with A's values.
Import that link into the client. Existing relay links also work. Editing an
enabled profile restarts the service after validation. A failed exit connection
fails the request. Disabling explicitly restores direct access.

`hy chain test` uses the first local Hydrogen Hysteria 2 listener and queries
api64.ipify.org through it. Pass the expected public IP as an argument when
B uses NAT or its public exit differs from its listener address. Status shows
the configured hop and service state. Compare the observed IP from the client
as well to verify the external path.

`sudo hy chain disable` keeps credentials for later use. `sudo hy chain remove`
asks for confirmation and deletes the saved profile. The enabled fragment in
`/etc/hydrogen/conf/hydrogen-chain.json` and the disabled profile at
`/etc/hydrogen/chain.disabled` contain credentials and have mode 0600.
Keep curl, openssl, jq, shuf and flock available on the relay.

## License

GPL-3.0. Based on [233boy/sing-box](https://github.com/233boy/sing-box).
Hydrogen translates the interface, names its command and service, and adds
explicit Hysteria 2 endpoints to link exports. See [LICENSE](LICENSE).
