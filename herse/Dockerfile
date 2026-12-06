# Image de base multi-arch (amd64 + aarch64), même approche que customha
ARG BUILD_FROM=ghcr.io/home-assistant/base-python:3.13-alpine3.22
FROM ${BUILD_FROM}

ARG XTERM_VERSION=6.0.0
ARG XTERM_FIT_VERSION=0.11.0

COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt

COPY herse /opt/herse

# Terminal xterm.js servi localement (pas de CDN : marche même sans Internet côté téléphone)
RUN mkdir -p /opt/herse/static/vendor /tmp/x /tmp/f \
    && wget -qO- "https://registry.npmjs.org/@xterm/xterm/-/xterm-${XTERM_VERSION}.tgz" | tar xz -C /tmp/x \
    && wget -qO- "https://registry.npmjs.org/@xterm/addon-fit/-/addon-fit-${XTERM_FIT_VERSION}.tgz" | tar xz -C /tmp/f \
    && cp /tmp/x/package/lib/xterm.js /tmp/x/package/css/xterm.css /tmp/f/package/lib/addon-fit.js /opt/herse/static/vendor/ \
    && rm -rf /tmp/x /tmp/f

LABEL \
    org.opencontainers.image.title="Home Assistant App: Herse" \
    org.opencontainers.image.description="Bastion SSH pour le réseau local" \
    org.opencontainers.image.source="https://github.com/k0s1nski/customha"

CMD ["python3", "/opt/herse/server.py"]
