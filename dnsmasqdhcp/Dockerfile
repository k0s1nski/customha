# https://contributors.home-assistant.io/apps/guides/dockerfile/
ARG BUILD_FROM=ghcr.io/home-assistant/base:3.24
FROM ${BUILD_FROM}

ENV LANG=C.UTF-8

# Setup base
RUN apk add --no-cache dnsmasq hostapd iptables iptables-legacy

# Copy root filesystem (executable bits are tracked in git)
COPY rootfs /

LABEL \
    org.opencontainers.image.title="Home Assistant App: Dnsmasq" \
    org.opencontainers.image.description="A simple DNS and DHCP server" \
    org.opencontainers.image.source="https://github.com/k0s1nski/customha"
