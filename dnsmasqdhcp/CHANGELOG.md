# Changelog

## 1.4.2

- Maintenance release

## 1.4.1

- Maintenance release

## 1.4.0

- Route Wi-Fi access point clients to the network through NAT

## 1.3.0

- Check DHCP options are coherent with the access point network

## 1.2.0

- Assign an IP address to the Wi-Fi access point

## 1.1.28

- Fix add-on halting at startup: scripts had CRLF line endings, and hostapd ran even when disabled
- Use the static host `name` in DHCP reservations
- Correct DHCP port (67/udp instead of 69/udp)
- Validate hostapd options; the Wi-Fi passphrase is now a password field
- Move to the multi-arch `ghcr.io/home-assistant/base:3.24` image and the new builder actions
- Drop armhf, armv7 and i386, which Home Assistant no longer supports

## 1.0.0

- Add on creation
