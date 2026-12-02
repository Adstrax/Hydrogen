# Hydrogen

Hydrogen is an English-language fork of 233boy's sing-box installer and manager.
The management command is `hy`. A fresh installation starts with one Hysteria 2
inbound. The project downloads the sing-box core from SagerNet.

## Install on Ubuntu

Run this on a VPS from a checkout of the desired release.

```bash
git clone https://github.com/Adstrax/Hydrogen.git
cd Hydrogen
sudo bash install.sh --local-install
sudo hy status
sudo hy help
```

Once a GitHub release exists, this command downloads its installer and the
Hydrogen release archive.

```bash
curl -fsSL https://github.com/Adstrax/Hydrogen/releases/latest/download/install.sh -o hydrogen-install.sh
sudo bash hydrogen-install.sh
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

## License

GPL-3.0. Based on [233boy/sing-box](https://github.com/233boy/sing-box).
Hydrogen translates the interface, names its command and service, and adds
explicit Hysteria 2 endpoints to link exports. See [LICENSE](LICENSE).
